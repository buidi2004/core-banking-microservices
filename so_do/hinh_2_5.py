# -*- coding: utf-8 -*-
"""Hình 2.5 v2 — Pipeline RAG (16cm × 12cm, lưới cm, không cắt mũi tên, không tràn chữ)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, seg, save, NAVY, GREEN, CRIMSON, GRAY, INK

W, H = 16.0, 12.0
fig, ax = new_fig(W, H)

# ---- hàng chính (y 6.6 – 8.5)
ym, mh = 6.6, 1.9
box(ax, 0.4, ym, 2.4, mh, ("Câu hỏi", "tiếng Việt"), "proc")
box(ax, 3.4, ym, 3.2, mh, ("Multi-query", "viết lại biến thể"), "proc")
box(ax, 7.1, ym, 3.5, mh, ("pgvector:5438", "knowledge_chunks", "vector(384)"), "data")
box(ax, 11.1, ym, 4.5, mh, ("Hybrid RRF", "+ CRAG-lite", "hợp nhất ngữ cảnh"), "proc")

arrow(ax, 2.8, ym + 0.95, 3.4, ym + 0.95)
ax.text(3.2, 8.62, "miss", ha="center", va="bottom", fontsize=8.0,
        color=INK, bbox=dict(boxstyle="round,pad=0.15", fc="white", ec="none"))
arrow(ax, 6.6, ym + 0.95, 7.1, ym + 0.95)
arrow(ax, 10.6, ym + 0.95, 11.1, ym + 0.95)

# ---- nhánh hit: Semantic cache (trên)
box(ax, 2.9, 9.7, 4.6, 1.6, ("Semantic cache", "<10 ms · TTL 7 ngày", "anti-collision"), "data")
arrow(ax, 4.9, ym + mh, 5.0, 9.7, "hit", color=GREEN, fs=8.0, off=(-0.35, 0.05), ha="right")

# ---- nhánh ingest: Chunking (dưới pgvector)
box(ax, 5.5, 2.5, 4.6, 1.7, ("Chunking theo heading", "parent 120 từ", "overlap ~17%"), "data", fs=8.5)
arrow(ax, 8.45, 4.1, 8.45, ym, "ingest", color=GRAY, fs=8.0, off=(0.15, 0), ls=(0, (4, 3)))

# ---- Gemini (ngoài) — trên phải
box(ax, 11.0, 9.7, 4.6, 1.6, ("Gemini flash-lite", "ngoài · 3-key failover", "JSON mode"), "ext")
arrow(ax, 13.3, ym + mh, 13.3, 9.7)

# ---- Extractive fallback (lỗi/fallback) — dưới Hybrid
box(ax, 11.1, 4.3, 4.5, 1.5, ("Extractive fallback", "QA thuần, không LLM"), "err")
arrow(ax, 13.0, ym, 13.0, 4.3 + 1.5, "", color=CRIMSON, ls=(0, (4, 3)))
ax.text(10.6, 6.05, "LLM lỗi / đất ngữ cảnh", ha="right", va="bottom", fontsize=8.0,
        color=INK, bbox=dict(boxstyle="round,pad=0.15", fc="white", ec="none"))

# ---- Answer (hàng dưới)
box(ax, 6.6, 0.5, 9.0, 1.5,
    ("Answer", "reasoning_steps[] · confidence_score", "grounding_warnings · latency_ms"), "proc")
# hybrid → answer (hành lang x = 10.85, tránh chunking & extractive)
seg(ax, 11.4, ym, 10.85, ym, NAVY)
seg(ax, 10.85, ym, 10.85, 2.2, NAVY)
arrow(ax, 10.85, 2.2, 10.85, 2.0, "", color=NAVY)
# gemini → answer (hành lang phải x = 15.8)
seg(ax, 14.6, 9.7 + 0.0, 15.8, 9.7, NAVY)
seg(ax, 15.8, 9.7, 15.8, 2.3, NAVY)
arrow(ax, 15.8, 2.3, 15.6, 2.3, "", color=NAVY)
# extractive → answer (chéo nét đứt đỏ)
arrow(ax, 12.9, 4.3, 14.3, 2.0, "", color=CRIMSON, ls=(0, (4, 3)))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_5"))
