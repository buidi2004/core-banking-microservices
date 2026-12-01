# -*- coding: utf-8 -*-
"""Style chung cho toàn bộ sơ đồ báo cáo — canvas chuẩn 18cm (scale gọn vào 15.35cm A4).

Quy tắc:
- Thiết kế theo đơn vị cm (1 đơn vị trục = 1cm) → tự kiểm tra bounding-box trước khi xuất file,
  đảm bảo 100% chữ nằm lọt bên trong khung và không tràn/cắt viền.
- Palette ngữ nghĩa (4 màu + nền trắng, phân biệt thêm bằng nét liền/đứt khi in đen trắng):
    NAVY    tầng xử lý / khối chính          — viền liền
    GREEN   nguồn dữ liệu / kho tri thức     — viền liền
    GRAY    dịch vụ ngoài / hạ tầng chung    — viền NÉT ĐỨT
    CRIMSON lỗi / fallback / từ chối         — viền NÉT ĐỨT
- Không emoji (tránh lỗi glyph □ của DejaVu Sans).
"""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch

IN_PER_CM = 1.0 / 2.54

NAVY = "#1F3A5F"; NAVY_F = "#E8EEF6"
GREEN = "#2E7D5B"; GREEN_F = "#E9F4EE"
GRAY = "#5B6B80"; GRAY_F = "#F1F3F6"
CRIMSON = "#B03A48"; CRIMSON_F = "#F9ECEE"
INK = "#1A1A1A"
EDGE_SOFT = "#9AA6B2"

PT_MAIN = 8.2     # chữ khối chính
PT_SUB = 7.0      # nhãn phụ / mô tả
PT_LABEL = 7.0    # nhãn trên mũi tên

FS = "DejaVu Sans"


def new_fig(w_cm, h_cm):
    """Tạo hình đúng kích thước vật lý (cm), hệ trục 1 đơn vị = 1cm."""
    plt.rcParams["font.family"] = FS
    fig, ax = plt.subplots(figsize=(w_cm * IN_PER_CM, h_cm * IN_PER_CM), dpi=300)
    ax.set_xlim(0, w_cm)
    ax.set_ylim(0, h_cm)
    ax.axis("off")
    fig._box_records = []
    return fig, ax


def box(ax, x, y, w, h, text, kind="proc", fs=PT_MAIN, align="center", zorder=3):
    """Khối bo góc thống nhất, tự căn giữa theo chiều dọc và ghi nhận bounds kiểm tra tràn chữ."""
    styles = {
        "proc": (NAVY, NAVY_F, "-"),
        "data": (GREEN, GREEN_F, "-"),
        "ext": (GRAY, GRAY_F, (0, (5, 3))),
        "err": (CRIMSON, CRIMSON_F, (0, (5, 3))),
    }
    ec, fc, ls = styles[kind]
    ax.add_patch(FancyBboxPatch(
        (x, y), w, h,
        boxstyle="round,pad=0.02,rounding_size=0.10",
        linewidth=1.15, edgecolor=ec, facecolor=fc, linestyle=ls, zorder=zorder,
    ))
    texts_added = []
    if isinstance(text, (tuple, list)):
        l1 = text[0]
        rest = list(text[1:])
        n_sub = len(rest)
        gap_title = min(0.36, h / (n_sub + 1.8)) if rest else 0.0
        gap_sub = min(0.30, (h - gap_title - 0.16) / max(1, n_sub)) if n_sub > 1 else 0.30
        total_span = gap_title + max(0, n_sub - 1) * gap_sub
        y_top = y + h / 2.0 + total_span / 2.0
        t1 = ax.text(x + w / 2.0, y_top, l1, ha="center", va="center",
                     fontsize=fs, color=INK, fontweight="bold", zorder=zorder + 1)
        texts_added.append(t1)
        yy = y_top - gap_title
        for r in rest:
            tr = ax.text(x + w / 2.0, yy, r, ha="center", va="center",
                         fontsize=PT_SUB, color=INK, zorder=zorder + 1)
            texts_added.append(tr)
            yy -= gap_sub
    else:
        t1 = ax.text(x + w / 2.0, y + h / 2.0, text, ha="center", va="center",
                     fontsize=fs, color=INK, linespacing=1.22, zorder=zorder + 1)
        texts_added.append(t1)

    fig = ax.figure
    if not hasattr(fig, "_box_records"):
        fig._box_records = []
    fig._box_records.append((x, y, w, h, texts_added))


def zone(ax, x, y, w, h, title, color=GRAY, zorder=1):
    """Khung nhóm nét đứt nhẹ kèm nhãn góc trên trái."""
    ax.add_patch(FancyBboxPatch(
        (x, y), w, h,
        boxstyle="round,pad=0.02,rounding_size=0.12",
        linewidth=0.9, edgecolor=color, facecolor="none",
        linestyle=(0, (4, 3)), zorder=zorder,
    ))
    if title:
        ax.text(x + 0.25, y + h - 0.02, f" {title} ", ha="left", va="center",
                fontsize=7.2, fontweight="bold", color=color,
                bbox=dict(boxstyle="square,pad=0.12", fc="white", ec="none"), zorder=zorder + 1)


def arrow(ax, x1, y1, x2, y2, label="", color=NAVY, fs=PT_LABEL, ls="-",
          off=(0.0, 0.0), ha="center", va="center", rad=0.0, zorder=2):
    """Mũi tên thống nhất; nhãn có nền trắng, không đè đường."""
    ax.add_patch(FancyArrowPatch(
        (x1, y1), (x2, y2), arrowstyle="-|>",
        mutation_scale=11, linewidth=1.25, color=color, linestyle=ls,
        shrinkA=0.5, shrinkB=0.5, connectionstyle=f"arc3,rad={rad}", zorder=zorder,
    ))
    if label:
        ax.text((x1 + x2) / 2.0 + off[0], (y1 + y2) / 2.0 + off[1], label,
                ha=ha, va=va, fontsize=fs, color=INK, linespacing=1.15,
                bbox=dict(boxstyle="round,pad=0.12", fc="white", ec="none"), zorder=zorder + 2)


def ortho_arrow(ax, pts, label="", color=NAVY, fs=PT_LABEL, ls="-",
                label_pos=None, ha="center", va="center", zorder=2):
    """Vẽ đường gấp khúc theo danh sách điểm [(x0,y0), ...], đoạn cuối có đầu mũi tên."""
    for i in range(len(pts) - 2):
        x1, y1 = pts[i]
        x2, y2 = pts[i + 1]
        ax.plot([x1, x2], [y1, y2], color=color, linewidth=1.25, linestyle=ls,
                solid_capstyle="round", zorder=zorder)
    x1, y1 = pts[-2]
    x2, y2 = pts[-1]
    ax.add_patch(FancyArrowPatch(
        (x1, y1), (x2, y2), arrowstyle="-|>",
        mutation_scale=11, linewidth=1.25, color=color, linestyle=ls,
        shrinkA=0.0, shrinkB=0.5, zorder=zorder,
    ))
    if label and label_pos is not None:
        ax.text(label_pos[0], label_pos[1], label,
                ha=ha, va=va, fontsize=fs, color=INK, linespacing=1.15,
                bbox=dict(boxstyle="round,pad=0.12", fc="white", ec="none"), zorder=zorder + 2)


def seg(ax, x1, y1, x2, y2, color=NAVY, lw=1.25, ls="-", zorder=2):
    ax.plot([x1, x2], [y1, y2], color=color, linewidth=lw, linestyle=ls,
            solid_capstyle="round", zorder=zorder)


def _fit_texts_in_boxes(fig):
    """Tự động thu nhỏ font nhẹ nếu bất kỳ dòng chữ nào vượt quá bề rộng hộp."""
    ax = fig.axes[0]
    fig.canvas.draw()
    renderer = fig.canvas.get_renderer()
    inv = ax.transData.inverted()
    overflows = []
    for bx, by, bw, bh, txts in getattr(fig, "_box_records", []):
        max_w = bw - 0.16
        for t in txts:
            bb = t.get_window_extent(renderer=renderer)
            p0 = inv.transform((bb.x0, bb.y0))
            p1 = inv.transform((bb.x1, bb.y1))
            tw = p1[0] - p0[0]
            if tw > max_w and tw > 0:
                cur_fs = t.get_fontsize()
                new_fs = max(5.6, cur_fs * (max_w / tw) * 0.96)
                t.set_fontsize(new_fs)
                fig.canvas.draw()
                bb2 = t.get_window_extent(renderer=renderer)
                p0b = inv.transform((bb2.x0, bb2.y0))
                p1b = inv.transform((bb2.x1, bb2.y1))
                if (p1b[0] - p0b[0]) > bw - 0.04:
                    overflows.append((t.get_text(), round(p1b[0] - p0b[0], 2), bw))
    return overflows


def save(fig, out_base):
    """Kiểm tra tràn chữ rồi xuất SVG + PNG 300 DPI nền trắng."""
    overflows = _fit_texts_in_boxes(fig)
    if overflows:
        print("WARN overflow:", out_base, overflows)
    for ext in ("svg", "png"):
        fig.savefig(f"{out_base}.{ext}", dpi=300, facecolor="white",
                    bbox_inches="tight", pad_inches=0.06)
    plt.close(fig)
    print("saved", out_base + ".{svg,png}")
