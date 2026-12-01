# -*- coding: utf-8 -*-
"""Hình 2.17 — Sơ đồ Use Case tổng thể hệ thống Sen Hồng Bank."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, save, NAVY, GREEN, CRIMSON, GRAY, INK
from matplotlib.patches import FancyBboxPatch

W, H = 19.6, 15.8
fig, ax = new_fig(W, H)


def actor(x, y, w, h, lines, kind="proc"):
    box(ax, x, y, w, h, lines, kind)


def usecase(x, y, w, h, lines, kind="proc"):
    styles = {
        "proc": (NAVY, "#EEF3FA", "-"),
        "data": (GREEN, "#EAF5EF", "-"),
        "ext": (GRAY, "#F2F4F7", (0, (4, 3))),
        "err": (CRIMSON, "#FAEEF0", (0, (4, 3))),
    }
    ec, fc, ls = styles[kind]
    ax.add_patch(FancyBboxPatch(
        (x, y), w, h,
        boxstyle="round,pad=0.02,rounding_size=0.45",
        linewidth=1.1, edgecolor=ec, facecolor=fc, linestyle=ls, zorder=3,
    ))
    text_str = "\n".join(lines) if isinstance(lines, (tuple, list)) else lines
    t = ax.text(x + w / 2.0, y + h / 2.0, text_str, ha="center", va="center",
                fontsize=7.3, fontweight="bold", color=INK, linespacing=1.22, zorder=4)
    fig._box_records.append((x, y, w, h, [t]))


# ---- SYSTEM BOUNDARY
zone(ax, 3.70, 0.35, 12.15, 15.05, "HỆ THỐNG NGÂN HÀNG SỐ SEN HỒNG BANK (14 RUNTIME MICROSERVICES)", NAVY)

# ---- LEFT ACTORS
actor(0.25, 11.75, 3.05, 1.65, ("Khách hàng", "Mobile Flutter App", "(ekyc_sdk)"), "proc")
actor(0.25, 6.80, 3.05, 1.65, ("Giao dịch viên", "Teller Portal :5173", "(Maker)"), "proc")
actor(0.25, 4.40, 3.05, 1.65, ("Kiểm soát viên", "Teller Portal :5173", "(Checker)"), "proc")
actor(0.25, 1.45, 3.05, 1.65, ("Quản trị & Rủi ro", "Vận hành · Đối soát", "Cấu hình Rule"), "proc")

# ---- RIGHT ACTORS
actor(16.25, 12.40, 3.10, 1.60, ("Chip CCCD / C06", "ICAO 9303 BAC/PACE", "Đối soát BCA"), "ext")
actor(16.25, 8.75, 3.10, 1.60, ("Gemini API & FCM", "Sinh văn bản LLM", "Push Notification"), "ext")
actor(16.25, 3.70, 3.10, 1.60, ("NAPAS / VietQR", "Chuyển tiền & Thẻ", "Đối soát EOD"), "ext")

# ---- USE CASES (CỘT TRÁI x=4.05..8.15, CỘT PHẢI x=11.15..15.45 -> khe giữa 3.00cm!)
usecase(4.05, 13.50, 4.10, 1.15, ("UC01: Định danh eKYC", "(Chụp CCCD + Selfie)"), "data")
usecase(11.15, 13.50, 4.30, 1.15, ("UC03: Quét chip CCCD NFC", "(Đọc DG1 / DG2 / DG13)"), "data")
usecase(4.05, 11.55, 4.10, 1.15, ("UC02: Xác thực GD >= 10tr", "(So khớp mặt 1:1 QĐ 2345)"), "err")
usecase(11.15, 11.55, 4.30, 1.15, ("UC05: Chữ ký số & Thiết bị", "(PIN · Biometric · Re-scan)"), "proc")

usecase(4.05, 9.45, 4.10, 1.15, ("UC04: Hỏi trợ lý AI Chatbot", "(JeV số dư · RAG chính sách)"), "data")
usecase(11.15, 9.45, 4.30, 1.15, ("UC06: Chuyển tiền P2P & QR", "(Saga · Sổ cái kép · Notify)"), "proc")
usecase(4.05, 7.65, 4.10, 1.15, ("UC07: Rủi ro & Hạn mức", "(gRPC risk-limit-service)"), "proc")

usecase(4.05, 5.65, 4.10, 1.15, ("UC08: Tạo phiếu nạp tiền", "(Maker · Quầy giao dịch)"), "proc")
usecase(11.15, 5.65, 4.30, 1.15, ("UC09: Duyệt 2 cấp & EOD", "(Checker · Két quỹ)"), "proc")

usecase(4.05, 3.55, 4.10, 1.15, ("UC10: Thẻ & Auth Switch", "(Phát hành · ISO 8583)"), "proc")
usecase(11.15, 3.55, 4.30, 1.15, ("UC11: Vay nhanh & Lịch trả", "(Thẩm định · CIC nhóm 1–5)"), "proc")
usecase(7.15, 1.05, 5.20, 1.25, ("UC12: Đối soát EOD & Rule", "(Break · Nạp tri thức RAG)"), "data")

# ---- QUAN HỆ ACTOR -> USE CASE
for uy in [14.07, 12.12, 10.02]:
    arrow(ax, 3.30, 12.57, 4.05, uy, "", color=NAVY)
arrow(ax, 3.30, 12.57, 11.15, 10.15, "", color=NAVY, rad=-0.08)
arrow(ax, 3.30, 12.57, 4.05, 4.12, "", color=NAVY, rad=0.12)
arrow(ax, 3.30, 12.15, 11.15, 4.12, "", color=NAVY, rad=-0.12)

arrow(ax, 3.30, 7.62, 4.05, 6.22, "", color=NAVY)
arrow(ax, 3.30, 5.22, 11.15, 6.22, "", color=NAVY)

arrow(ax, 3.30, 2.27, 7.15, 1.67, "", color=NAVY)
arrow(ax, 3.30, 2.27, 4.05, 8.22, "", color=NAVY)

arrow(ax, 15.45, 14.07, 16.25, 13.20, "", color=GRAY, ls=(0, (4, 3)))
arrow(ax, 8.15, 10.02, 16.25, 9.65, "", color=GRAY, ls=(0, (4, 3)), rad=-0.06)
arrow(ax, 15.45, 10.02, 16.25, 9.30, "", color=GRAY, ls=(0, (4, 3)))
arrow(ax, 15.45, 4.12, 16.25, 4.50, "", color=GRAY, ls=(0, (4, 3)))
arrow(ax, 12.35, 1.67, 16.25, 4.10, "", color=GRAY, ls=(0, (4, 3)))

# ---- QUAN HỆ <<include>> / <<extend>> TRONG KHE 3.00cm
arrow(ax, 8.15, 14.07, 11.15, 14.07, "<<include>>", color=GREEN, ls=(0, (3, 2)), off=(0.0, 0.25), fs=6.5)
arrow(ax, 13.30, 13.50, 13.30, 12.70, "<<include>>", color=NAVY, ls=(0, (3, 2)), off=(0.85, 0.0), fs=6.5)
arrow(ax, 6.10, 11.55, 11.75, 10.60, "<<extend>> GD>=10tr", color=CRIMSON, ls=(0, (3, 2)), off=(0.35, 0.10), fs=6.5)
arrow(ax, 11.15, 9.65, 8.15, 8.22, "<<include>>", color=NAVY, ls=(0, (3, 2)), off=(0.0, 0.20), fs=6.5)
arrow(ax, 8.15, 6.22, 11.15, 6.22, "<<include>>", color=NAVY, ls=(0, (3, 2)), off=(0.0, 0.25), fs=6.5)

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_17_usecase"))
