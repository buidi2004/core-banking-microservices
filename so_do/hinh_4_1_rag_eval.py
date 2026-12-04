# -*- coding: utf-8 -*-
"""Hình 4.1 — Biểu đồ kết quả eval retrieval 153 câu golden trước và sau tối ưu CRAG merge."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from style_common import IN_PER_CM, NAVY, GREEN, CRIMSON, GRAY, INK

plt.rcParams["font.family"] = "DejaVu Sans"
fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(17.6 * IN_PER_CM, 8.8 * IN_PER_CM), dpi=300)

configs = ["Baseline\n(Trước CRAG)", "Hybrid RRF +\nCRAG Merge", "CRAG +\nbge-reranker (GPU)"]
hit4 = [74.5, 85.6, 81.3]
mrr = [62.1, 74.8, 70.4]

x = np.arange(len(configs))
w = 0.34

b1 = ax1.bar(x - w/2, hit4, w, label="Hit@4 (%)", color=NAVY)
b2 = ax1.bar(x + w/2, mrr, w, label="MRR@4 (%)", color=GREEN)
ax1.set_ylim(0, 102)
ax1.set_xticks(x)
ax1.set_xticklabels(configs, fontsize=8.0)
ax1.set_ylabel("Tỷ lệ (%)", fontsize=8.5)
ax1.set_title("Độ chính xác truy hồi (153 câu golden)", fontsize=9.2, fontweight="bold", color=INK)
ax1.legend(fontsize=7.8, loc="upper right")
ax1.grid(axis="y", linestyle="--", alpha=0.4)

for bar in list(b1) + list(b2):
    h = bar.get_height()
    ax1.text(bar.get_x() + bar.get_width()/2, h + 1.5, f"{h:.1f}%", ha="center", va="bottom", fontsize=7.5, fontweight="bold")

# Biểu đồ 2: Độ trễ trung vị (ms)
latencies = [42.0, 68.5, 315.0]
colors2 = [GRAY, GREEN, CRIMSON]
b3 = ax2.bar(configs, latencies, width=0.48, color=colors2)
ax2.set_ylim(0, 370)
ax2.set_xticks(range(len(configs)))
ax2.set_xticklabels(configs, fontsize=8.0)
ax2.set_ylabel("Độ trễ trung vị (ms)", fontsize=8.5)
ax2.set_title("Độ trễ truy hồi trên GPU GTX 1650", fontsize=9.2, fontweight="bold", color=INK)
ax2.grid(axis="y", linestyle="--", alpha=0.4)

for bar in b3:
    h = bar.get_height()
    ax2.text(bar.get_x() + bar.get_width()/2, h + 6, f"{h:.1f} ms", ha="center", va="bottom", fontsize=7.8, fontweight="bold")

fig.tight_layout(pad=1.2)
out_dir = os.path.dirname(os.path.abspath(__file__))
fig.savefig(os.path.join(out_dir, "hinh_4_1_rag_eval.png"), dpi=300, bbox_inches="tight", facecolor="white")
fig.savefig(os.path.join(out_dir, "hinh_4_1_rag_eval.svg"), bbox_inches="tight", facecolor="white")
plt.close(fig)
print("OK hinh_4_1_rag_eval")
