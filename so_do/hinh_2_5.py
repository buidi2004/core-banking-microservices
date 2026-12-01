# -*- coding: utf-8 -*-
"""Hình 2.5 — Pipeline RAG AdvancedRAGEngine (Hybrid RRF + CRAG-lite + Semantic Cache)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.0, 13.2
fig, ax = new_fig(W, H)

# ---- HÀNG CHÍNH (y = 7.0..8.85)
ym, mh = 7.0, 1.85
box(ax, 0.55, ym, 2.65, mh, ("Câu hỏi", "tiếng Việt"), "proc")
box(ax, 3.85, ym, 3.45, mh, ("Multi-query", "Viết lại biến thể"), "proc")
box(ax, 8.35, ym, 3.85, mh, ("pgvector :5438", "knowledge_chunks", "vector(384)"), "data")
box(ax, 12.95, ym, 4.45, mh, ("Hybrid RRF", "+ CRAG-lite", "Hợp nhất ngữ cảnh"), "proc")

arrow(ax, 3.20, ym + 0.92, 3.85, ym + 0.92, "", color=NAVY)
arrow(ax, 7.30, ym + 0.92, 8.35, ym + 0.92, "miss", color=NAVY, off=(0.0, 0.25))
arrow(ax, 12.20, ym + 0.92, 12.95, ym + 0.92, "", color=NAVY)

# ---- NHÁNH HIT: SEMANTIC CACHE (TRÊN)
box(ax, 3.00, 10.6, 5.15, 1.70, ("Semantic cache", "< 10 ms · TTL 7 ngày", "Chống xung đột ngữ nghĩa"), "data")
arrow(ax, 5.57, ym + mh, 5.57, 10.6, "hit", color=GREEN, off=(-0.40, 0.0), ha="right")
ortho_arrow(ax, [(3.00, 11.45), (0.20, 11.45), (0.20, 1.30), (6.65, 1.30)],
            "trả thẳng (< 10 ms)", color=GREEN, label_pos=(2.8, 1.30))

# ---- NHÁNH INGEST: CHUNKING (DƯỚI PGVECTOR)
box(ax, 7.60, 3.55, 4.70, 1.75,
    ("Chunking theo heading", "Parent 120 từ · overlap ~17%", "63 tệp tri thức .md"), "data")
arrow(ax, 10.27, 5.30, 10.27, ym, "ingest", color=GRAY, ls=(0, (4, 3)), off=(0.55, 0.0))

# ---- GEMINI (NGOÀI) — TRÊN PHẢI
box(ax, 12.95, 10.6, 4.45, 1.70, ("Gemini flash-lite", "Ngoài · 3-key failover", "JSON mode"), "ext")
arrow(ax, 15.17, ym + mh, 15.17, 10.6, "prompt", color=NAVY, off=(0.58, 0.0))

# ---- EXTRACTIVE FALLBACK — DƯỚI HYBRID RRF
box(ax, 12.95, 3.90, 4.45, 1.65, ("Extractive fallback", "QA thuần, không LLM"), "err")
arrow(ax, 15.17, ym, 15.17, 5.55, "LLM lỗi /\nthiếu ngữ cảnh", color=CRIMSON, ls=(0, (4, 3)),
      off=(0.0, 0.0), ha="center")

# ---- ANSWER (HÀNG DƯỚI)
box(ax, 6.65, 0.45, 10.45, 1.70,
    ("Answer (Phản hồi chatbot)",
     "reasoning_steps[] · confidence_score",
     "grounding_warnings · latency_ms"), "proc")

# Gemini -> Answer (hành lang phải x = 17.75)
ortho_arrow(ax, [(17.40, 11.45), (17.75, 11.45), (17.75, 1.30), (17.10, 1.30)], "", color=NAVY)
# Hybrid RRF -> Answer (khe giữa Chunking và Extractive: x = 12.62)
ortho_arrow(ax, [(12.95, 7.45), (12.62, 7.45), (12.62, 2.15)], "", color=NAVY)
# Extractive fallback -> Answer
arrow(ax, 15.17, 3.90, 15.17, 2.15, "", color=CRIMSON, ls=(0, (4, 3)))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_5"))
