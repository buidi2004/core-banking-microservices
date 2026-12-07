"""
Offline Knowledge Base Enrichment (Bước 2: Doc2Query + Contextual Chunking).

Chạy OFFLINE 1 lần (và tăng dần khi có section mới — cache theo SHA-256 vào
`data/.kb_enrichment_cache.json`, chi phí runtime = 0ms):
1. Contextual Chunk: sinh 1-2 câu bối cảnh cho mỗi parent section để ghép sau
   breadcrumb khi embed.
2. Doc2Query: sinh 3-5 câu hỏi tự nhiên khách hàng hay hỏi cho mỗi parent section
   để index cùng parent_id, thu hẹp khoảng cách diễn đạt (đặc biệt hữu ích ở
   LOANS / CARDS / GENERAL_ACCOUNT).
3. Xuất `eval/doc2query_train_pairs.jsonl` chứa các cặp (câu hỏi sinh ra → parent_content)
   để fine-tune embedding mà hoàn toàn không rò rỉ golden_questions.json.

Chạy:
  python scripts/enrich_kb_offline.py --batch-size 6 --sleep 2.0
"""

import argparse
import hashlib
import json
import re
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.config import settings  # noqa: E402

DATA_DIR = Path(settings.DATA_DIR)
CACHE_PATH = DATA_DIR / ".kb_enrichment_cache.json"
PAIRS_OUT_PATH = SERVICE_ROOT / "eval" / "doc2query_train_pairs.jsonl"


def extract_sections_from_markdown(file_path: Path) -> List[Dict[str, str]]:
    """Tách section (# / ## / ###) giống hệt rag_engine.ingest_markdown_file."""
    content = file_path.read_text(encoding="utf-8")
    lines = content.split("\n")
    h1 = file_path.name
    for line in lines:
        if line.startswith("# "):
            h1 = line[2:].strip()
            break

    raw_sections = re.split(r"(^#{1,3}\s+.+)", content, flags=re.MULTILINE)
    sections: List[Dict[str, str]] = []
    i = 1
    while i < len(raw_sections):
        heading_raw = raw_sections[i].strip()
        body = raw_sections[i + 1].strip() if i + 1 < len(raw_sections) else ""
        if not body:
            i += 2
            continue
        full_parent = f"{heading_raw}\n{body}"
        clean_heading = heading_raw.lstrip("#").strip()
        sec_hash = hashlib.sha256(full_parent.encode("utf-8")).hexdigest()[:16]
        sections.append({
            "hash": sec_hash,
            "source_file": file_path.name,
            "h1": h1,
            "heading": clean_heading,
            "parent_content": full_parent,
        })
        i += 2
    return sections


def load_enrichment_cache(cache_path: Path = CACHE_PATH) -> Dict[str, Dict[str, Any]]:
    if not cache_path.exists():
        return {}
    try:
        data = json.loads(cache_path.read_text(encoding="utf-8"))
        return data.get("sections", {}) if isinstance(data, dict) else {}
    except Exception:
        return {}


def save_enrichment_cache(sections_map: Dict[str, Dict[str, Any]], cache_path: Path = CACHE_PATH) -> None:
    payload = {
        "version": 1,
        "count": len(sections_map),
        "sections": sections_map,
    }
    cache_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


def _heuristic_enrich_section(sec: Dict[str, str]) -> Dict[str, Any]:
    """Fallback nhẹ nếu LLM API hết quota: tạo bối cảnh từ H1+heading và câu hỏi mẫu."""
    h1 = sec["h1"]
    hd = sec["heading"]
    ctx = f"Phần này thuộc tài liệu '{h1}', trình bày chi tiết về '{hd}' tại Ngân hàng Số Sen Hồng."
    questions = [
        f"{hd} tại Sen Hồng Bank như thế nào?",
        f"Quy định và thông tin về {hd.lower()} là gì?",
        f"Hướng dẫn chi tiết {hd.lower()} trên app Sen Hồng?",
    ]
    return {"context": ctx, "questions": questions, "generator": "heuristic"}


_DEAD_KEYS: set = set()


def _enrich_batch_with_llm(rag_engine: Any, batch: List[Dict[str, str]], timeout: float = 35.0) -> Dict[str, Dict[str, Any]]:
    """Gọi Gemini sinh context + 3-5 Doc2Query cho 1 batch section."""
    client_items = list(getattr(rag_engine, "llm_clients", {}).items())
    if not client_items:
        return {}

    sec_blocks = []
    for sec in batch:
        preview = sec["parent_content"][:800]
        sec_blocks.append(
            f"[ID={sec['hash']}] Tài liệu: {sec['h1']} | Mục: {sec['heading']}\n{preview}"
        )
    joined = "\n\n---\n\n".join(sec_blocks)

    prompt = f"""Bạn là chuyên gia dữ liệu tìm kiếm (RAG) cho ngân hàng số Sen Hồng Bank.
Với MỖI section dưới đây (xác định bởi ID), hãy sinh:
1. "context": 1-2 câu ngắn tiếng Việt nêu rõ bối cảnh tài liệu/sản phẩm/đối tượng áp dụng của đoạn này.
2. "questions": mảng 3 câu hỏi thực tế mà khách hàng Việt Nam hay gõ (gồm cả câu ngắn/viết tắt phổ biến nếu hợp lý) mà section này trả lời trực tiếp.

DANH SÁCH SECTION:
{joined}

CHỈ TRẢ VỀ JSON HỢP LỆ DẠNG:
{{
  "items": [
    {{
      "id": "<ID>",
      "context": "...",
      "questions": ["...", "...", "..."]
    }}
  ]
}}"""

    for key, client in client_items:
        if key in _DEAD_KEYS:
            continue
        for attempt in range(2):
            try:
                resp = client.chat.completions.create(
                    model=rag_engine.llm_model,
                    messages=[
                        {"role": "system", "content": "Chỉ trả về JSON thuần túy hợp lệ, không markdown."},
                        {"role": "user", "content": prompt},
                    ],
                    temperature=0.2,
                    max_tokens=4000,
                    timeout=timeout,
                )
                raw = resp.choices[0].message.content or ""
                parsed = rag_engine._safe_parse_llm_json(raw)
                items = parsed.get("items") if isinstance(parsed, dict) else None
                if isinstance(items, list):
                    out: Dict[str, Dict[str, Any]] = {}
                    for it in items:
                        if not isinstance(it, dict):
                            continue
                        sid = str(it.get("id") or "").strip()
                        ctx = str(it.get("context") or "").strip()
                        qs = [str(q).strip() for q in (it.get("questions") or []) if str(q).strip()]
                        if sid and (ctx or qs):
                            out[sid] = {
                                "context": ctx,
                                "questions": qs[:5],
                                "generator": rag_engine.llm_model,
                            }
                    if out:
                        return out
            except Exception as exc:
                err_str = str(exc)
                if "403" in err_str or "PERMISSION_DENIED" in err_str:
                    _DEAD_KEYS.add(key)
                    break
                if ("429" in err_str or "RESOURCE_EXHAUSTED" in err_str) and attempt == 0:
                    time.sleep(5.0)
                    continue
                break
    return {}


def export_training_pairs(sections: List[Dict[str, str]], cache: Dict[str, Dict[str, Any]], out_path: Path = PAIRS_OUT_PATH) -> int:
    """Xuất cặp (doc2query -> parent_content) để fine-tune embedding mà không rò rỉ golden."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    count = 0
    with open(out_path, "w", encoding="utf-8") as f:
        for sec in sections:
            entry = cache.get(sec["hash"])
            if not entry:
                continue
            for q in entry.get("questions", []):
                row = {
                    "query": q,
                    "positive": sec["parent_content"][:1500],
                    "source_file": sec["source_file"],
                    "heading": sec["heading"],
                }
                f.write(json.dumps(row, ensure_ascii=False) + "\n")
                count += 1
    return count


def run_offline_enrichment(
    rag_engine: Optional[Any] = None,
    batch_size: int = 6,
    max_batches: int = 0,
    sleep_seconds: float = 2.0,
    heuristic_only: bool = False,
) -> Dict[str, Any]:
    """Làm giàu toàn bộ section trong data/*.md và lưu cache tăng dần."""
    all_sections: List[Dict[str, str]] = []
    for md_file in sorted(DATA_DIR.glob("*.md")):
        all_sections.extend(extract_sections_from_markdown(md_file))

    cache = load_enrichment_cache()
    missing = [s for s in all_sections if s["hash"] not in cache]

    llm_enriched = 0
    heuristic_enriched = 0

    batches = [missing[i : i + batch_size] for i in range(0, len(missing), batch_size)]
    if max_batches > 0:
        batches = batches[:max_batches]

    for b_idx, batch in enumerate(batches, start=1):
        res_map: Dict[str, Dict[str, Any]] = {}
        if not heuristic_only and rag_engine is not None:
            res_map = _enrich_batch_with_llm(rag_engine, batch)

        for sec in batch:
            h = sec["hash"]
            if h in res_map:
                cache[h] = {
                    **res_map[h],
                    "source_file": sec["source_file"],
                    "heading": sec["heading"],
                }
                llm_enriched += 1
            else:
                cache[h] = {
                    **_heuristic_enrich_section(sec),
                    "source_file": sec["source_file"],
                    "heading": sec["heading"],
                }
                heuristic_enriched += 1

        save_enrichment_cache(cache)
        print(f"[Enrich batch {b_idx}/{len(batches)}] llm={llm_enriched}, heuristic={heuristic_enriched}")
        if not heuristic_only and sleep_seconds > 0 and b_idx < len(batches):
            time.sleep(sleep_seconds)

    pairs_count = export_training_pairs(all_sections, cache)
    return {
        "total_sections": len(all_sections),
        "cached_total": len(cache),
        "llm_enriched": llm_enriched,
        "heuristic_enriched": heuristic_enriched,
        "training_pairs_exported": pairs_count,
        "cache_path": str(CACHE_PATH),
    }


def main():
    parser = argparse.ArgumentParser(description="Offline Doc2Query + Contextual Chunk enrichment")
    parser.add_argument("--batch-size", type=int, default=6)
    parser.add_argument("--max-batches", type=int, default=0, help="0 = chạy hết toàn bộ KB")
    parser.add_argument("--sleep", type=float, default=2.0)
    parser.add_argument("--heuristic-only", action="store_true")
    args = parser.parse_args()

    engine = None
    if not args.heuristic_only:
        from app.rag_engine import rag_engine
        engine = rag_engine

    res = run_offline_enrichment(
        rag_engine=engine,
        batch_size=args.batch_size,
        max_batches=args.max_batches,
        sleep_seconds=args.sleep,
        heuristic_only=args.heuristic_only,
    )
    print(json.dumps(res, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
