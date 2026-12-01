# -*- coding: utf-8 -*-
"""Hình 2.4 — Sơ đồ dispatch đa tầng 7 lớp của chatbot-service."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, NAVY

W, H = 16.0, 15.0
fig, ax = new_fig(W, H)

tiers = [
    ("L1 · SECURITY GUARDRAILS", "Regex chặn cứng OTP / PIN / kịch bản lừa đảo · < 1 ms", "err"),
    ("L1.5 · DISAMBIGUATION", "Làm rõ đa lượt, hỏi lại câu mơ hồ · < 1 ms", "proc"),
    ("L1.6 · LONG-QUERY HANDLER", "~19 kịch bản đa ý định phản hồi tức thì · < 1 ms", "proc"),
    ("L1.7 · APP FEATURE CATALOG", "Hướng dẫn thao tác ứng dụng + nút điều hướng · < 1 ms", "proc"),
    ("L2 · JEV SYSTEM ONE", "Router zero-LLM, DIVERT_INTERNAL truy xuất dữ liệu thật · < 10 ms", "data"),
    ("L3 · REACT AGENT", "Tool-calling: get_account_summary · calculate_interest… · 1 vòng LLM", "proc"),
    ("FALLBACK RAG (CRAG-LITE)", "AdvancedRAGEngine — Hybrid RRF + pgvector · ~1,5–3,5 s", "proc"),
]

m = 0.45
bw = W - 2 * m
bh = 1.15
gap = 0.56
top = H - 0.35

ys = []
y = top - bh
for name, desc, kind in tiers:
    box(ax, m, y, bw, bh, (name, desc), kind)
    ys.append(y)
    y -= bh + gap

for i in range(len(tiers) - 1):
    y_from = ys[i]
    y_to = ys[i + 1] + bh
    arrow(ax, W / 2.0, y_from, W / 2.0, y_to, "không chạm", color=NAVY, fs=7.5,
          off=(0.25, 0.0), ha="left", va="center")

y_bot = ys[-1] - gap - 1.65
box(ax, m, y_bot, bw, 1.65,
    ("Gemini flash-lite (dịch vụ ngoài)", "3-key failover · JSON mode", "-> Extractive fallback không-LLM khi LLM lỗi hoặc thiếu ngữ cảnh"),
    "ext")
arrow(ax, W / 2.0, ys[-1], W / 2.0, y_bot + 1.65, "sinh văn bản", color=NAVY, fs=7.5,
      off=(0.25, 0.0), ha="left", va="center")

from style_common import save
save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_4"))
