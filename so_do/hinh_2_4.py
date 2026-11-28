# -*- coding: utf-8 -*-
"""Hình 2.4 — Sơ đồ dispatch đa tầng 7 lớp của chatbot-service (canvas 16cm, không tiêu đề trong ảnh).
Nội dung giữ nguyên bản cũ; nhãn độ trễ ghép vào dòng mô tả; chip latency tách bỏ (trùng lặp)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 16.0, 14.3
fig, ax = new_fig(W, H)

tiers = [
    ("L1 · SECURITY GUARDRAILS", "Regex chặn cứng OTP/PIN/lừa đảo · <1 ms", "err"),
    ("L1.5 · DISAMBIGUATION", "Rewrite đa lượt, hỏi lại câu mơ hồ · <1 ms", "proc"),
    ("L1.6 · LONG-QUERY HANDLER", "~19 kịch bản đa ý định canned · <1 ms", "proc"),
    ("L1.7 · APP CATALOG", "Hướng dẫn thao tác + lead action · <1 ms", "proc"),
    ("L2 · JEV SYSTEM ONE", "Router zero-LLM, DIVERT_INTERNAL fetch dữ liệu thật · <10 ms", "data"),
    ("L3 · REACT AGENT", "Tool-calling: get_account_summary · calculate_interest… · 1 vòng LLM", "proc"),
    ("FALLBACK RAG", "AdvancedRAGEngine — pipeline đầy đủ · ~1,5–3,5 s", "proc"),
]

m = 0.4                      # lề trái/phải
bw = W - 2 * m               # rộng khối
bh = 1.15                    # cao khối
gap = 0.52                   # khoảng cách giữa 2 khối (chứa mũi tên)
top = H - 0.4                # mép trên

ys = []
y = top - bh
for name, desc, kind in tiers:
    box(ax, m, y, bw, bh, (name, desc), kind, align="left")
    ys.append(y)
    y -= bh + gap

# mũi tên nối tầng + nhãn "không chạm"
for i in range(len(tiers) - 1):
    y_from = ys[i]
    y_to = ys[i + 1] + bh
    arrow(ax, W / 2, y_from, W / 2, y_to, "không chạm", color=NAVY, fs=8.0,
          off=(0.28, -0.26), ha="left")

# khối LLM cuối (dịch vụ ngoài — nét đứt)
y_bot = y - 0.95
box(ax, m, y_bot, bw, 1.7,
    ("Gemini flash-lite (ngoài)", "3-key failover · JSON mode", "→ extractive fallback không-LLM khi LLM lỗi / thiếu ngữ cảnh"),
    "ext", align="left")
arrow(ax, W / 2, ys[-1], W / 2, y_bot + 1.7, "", color=NAVY)

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_4"))
