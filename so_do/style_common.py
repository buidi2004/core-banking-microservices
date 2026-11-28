# -*- coding: utf-8 -*-
"""Style chung cho toàn bộ sơ đồ báo cáo — canvas đúng 16cm (chiều rộng vùng chữ A4).

Quy tắc:
- Thiết kế theo đơn vị cm (1 đơn vị trục = 1cm in ra) → fontsize (pt) = cỡ chữ in thật.
  Chữ chính ≥ 9pt, nhãn phụ ≥ 8pt.
- Palette ngữ nghĩa (tối đa 4 màu + nền trắng, phân biệt thêm bằng nét liền/đứt để in đen trắng):
    NAVY    tầng xử lý / khối chính          — viền liền
    GREEN   nguồn dữ liệu / kho tri thức     — viền liền
    GRAY    dịch vụ ngoài / hạ tầng chung    — viền NÉT ĐỨT
    CRIMSON lỗi / fallback / từ chối         — viền NÉT ĐỨT
- Không tiêu đề trong ảnh (caption Word đảm nhiệm). Nền trắng, DejaVu Sans (đủ dấu tiếng Việt).
"""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch

CM = 2.54 / 2.54  # placeholder
IN_PER_CM = 1 / 2.54

NAVY = "#1F3A5F"; NAVY_F = "#E8EEF6"
GREEN = "#2E7D5B"; GREEN_F = "#E9F4EE"
GRAY = "#5B6B80"; GRAY_F = "#F1F3F6"
CRIMSON = "#B03A48"; CRIMSON_F = "#F9ECEE"
INK = "#1A1A1A"
EDGE_SOFT = "#9AA6B2"

PT_MAIN = 9.0     # chữ khối chính
PT_SUB = 8.0      # nhãn phụ / mô tả
PT_LABEL = 8.0    # nhãn trên mũi tên

FS = "DejaVu Sans"


def new_fig(w_cm, h_cm):
    """Tạo hình đúng kích thước vật lý (cm), hệ trục 1 đơn vị = 1cm."""
    fig, ax = plt.subplots(figsize=(w_cm * IN_PER_CM, h_cm * IN_PER_CM), dpi=300)
    ax.set_xlim(0, w_cm)
    ax.set_ylim(0, h_cm)
    ax.axis("off")
    return fig, ax


def box(ax, x, y, w, h, text, kind="proc", fs=PT_MAIN, align="center"):
    """Khối bo góc thống nhất. kind: proc | data | ext | err
    text: chuỗi (căn giữa) hoặc (dong1, dong2) — dong1 in đậm 9pt, dong2 8pt."""
    styles = {
        "proc": (NAVY, NAVY_F, "-"),
        "data": (GREEN, GREEN_F, "-"),
        "ext": (GRAY, GRAY_F, (0, (5, 3))),
        "err": (CRIMSON, CRIMSON_F, (0, (5, 3))),
    }
    ec, fc, ls = styles[kind]
    ax.add_patch(FancyBboxPatch((x, y), w, h,
                 boxstyle="round,pad=0.02,rounding_size=0.10",
                 linewidth=1.2, edgecolor=ec, facecolor=fc, linestyle=ls))
    if isinstance(text, (tuple, list)):
        l1 = text[0]
        rest = text[1:]
        ax.text(x + w / 2, y + h - 0.42, l1, ha="center", va="center",
                fontsize=fs, color=INK, fontweight="bold", linespacing=1.15)
        yy = y + h - 0.42 - 0.34
        for r in rest:
            ax.text(x + w / 2, yy, r, ha="center", va="center",
                    fontsize=PT_SUB, color=INK, linespacing=1.15)
            yy -= 0.32
    else:
        ax.text(x + w / 2, y + h / 2, text, ha="center", va="center",
                fontsize=fs, color=INK, linespacing=1.25)


def arrow(ax, x1, y1, x2, y2, label="", color=NAVY, fs=PT_LABEL, ls="-",
          off=(0.15, 0.0), ha="left", va="bottom", rad=0.0):
    """Mũi tên thống nhất; nhãn có nền trắng, không đè đường."""
    ax.add_patch(FancyArrowPatch((x1, y1), (x2, y2), arrowstyle="-|>",
                 mutation_scale=13, linewidth=1.4, color=color, linestyle=ls,
                 shrinkA=1, shrinkB=1, connectionstyle=f"arc3,rad={rad}"))
    if label:
        ax.text((x1 + x2) / 2 + off[0], (y1 + y2) / 2 + off[1], label,
                ha=ha, va=va, fontsize=fs, color=INK, linespacing=1.15,
                bbox=dict(boxstyle="round,pad=0.18", fc="white", ec="none"))


def seg(ax, x1, y1, x2, y2, color=NAVY, lw=1.4, ls="-"):
    ax.add_patch(FancyArrowPatch((x1, y1), (x2, y2), arrowstyle="-",
                 linewidth=lw, color=color, linestyle=ls, shrinkA=0, shrinkB=0))


def save(fig, out_base):
    """Xuất SVG (bản gốc) + PNG 300 DPI nền trắng."""
    for ext in ("svg", "png"):
        fig.savefig(f"{out_base}.{ext}", dpi=300, facecolor="white",
                    bbox_inches="tight", pad_inches=0.05)
    plt.close(fig)
    print("saved", out_base + ".{svg,png}")
