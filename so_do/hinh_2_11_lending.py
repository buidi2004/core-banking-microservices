# -*- coding: utf-8 -*-
"""Hình 2.16 — Kiến trúc Lending (:8089), Risk Limit (:8086) & Reconciliation (:8088)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 13.4
fig, ax = new_fig(W, H)

# ---- CLIENT & GATEWAY
box(ax, 5.0, 11.6, 8.0, 1.35, ("Mobile App / Teller Portal", "Vay nhanh · Quản trị hạn mức · Đối soát EOD"), "proc")
box(ax, 5.0, 9.2, 8.0, 1.40, ("API Gateway (:8080)", "Route /loans · /risk · /reconciliation"), "proc")
arrow(ax, 9.0, 11.6, 9.0, 10.6, "HTTPS", color=NAVY, off=(0.65, 0.0))

# ---- 3 SERVICES POLYGLOT (HÀNG GIỮA, 1.0 cm gaps)
box(ax, 0.5, 5.5, 5.0, 2.20,
    ("Lending Service (.NET 9 :8089)",
     "Hồ sơ vay · Lịch trả nợ",
     "Phân nhóm nợ CIC 1–5 · Quartz"), "proc")
box(ax, 6.5, 5.5, 5.0, 2.20,
    ("Risk Limit Service (Go :8086)",
     "gRPC :9191 · Rule động JSON",
     "Scoring gian lận · Velocity"), "proc")
box(ax, 12.5, 5.5, 5.0, 2.20,
    ("Reconciliation (.NET 9 :8088)",
     "Đối soát EOD NAPAS / VietQR",
     "Break Lifecycle · Adjustment"), "proc")

ortho_arrow(ax, [(7.0, 9.2), (7.0, 8.45), (3.0, 8.45), (3.0, 7.7)], "", color=NAVY)
arrow(ax, 9.0, 9.2, 9.0, 7.7, "", color=NAVY)
ortho_arrow(ax, [(11.0, 9.2), (11.0, 8.45), (15.0, 8.45), (15.0, 7.7)], "", color=NAVY)

# Liên kết ngang Lending -> Risk Limit (gRPC :9191)
arrow(ax, 5.5, 6.6, 6.5, 6.6, "gRPC", color=NAVY, off=(0.0, 0.25))

# ---- TẦNG GIỮA DƯỚI: PAYMENT (trái) & KAFKA/REDIS (phải)
box(ax, 0.5, 2.6, 5.0, 1.75,
    ("Payment Service (:8083)",
     "Giải ngân & Thu nợ nội bộ",
     "Gọi Risk Check gRPC :9191"), "ext")
box(ax, 11.8, 2.6, 5.7, 1.75,
    ("Kafka (:9092) & Redis (:6379)",
     "Sự kiện giao dịch đối soát EOD",
     "Velocity Counter & Lock"), "data")

arrow(ax, 2.3, 5.5, 2.3, 4.35, "HTTP nội bộ", color=NAVY, off=(0.95, 0.0))
ortho_arrow(ax, [(10.2, 5.5), (10.2, 4.85), (13.3, 4.85), (13.3, 4.35)],
            "Velocity / Events", color=GRAY, ls=(0, (4, 3)), label_pos=(11.75, 4.85))
arrow(ax, 15.0, 5.5, 15.0, 4.35, "Consume / Lock", color=GRAY, ls=(0, (4, 3)), off=(1.15, 0.0))

# ---- TẦNG ĐÁY: POSTGRESQL POLYGLOT (RỘNG, KHÔNG CẮT CHÉO)
box(ax, 5.8, 0.35, 11.7, 1.55,
    ("PostgreSQL Polyglot (:5439)",
     "ewallet_lending_db  |  ewallet_risk_db  |  ewallet_reconciliation_db"), "data")

# Lending -> DB (đi giữa khe Payment & PostgreSQL: x=5.95)
ortho_arrow(ax, [(4.7, 5.5), (4.7, 4.9), (6.4, 4.9), (6.4, 1.90)], "", color=GREEN)
# Risk Limit -> DB (thẳng xuống)
arrow(ax, 8.6, 5.5, 8.6, 1.90, "pgxpool", color=GREEN, off=(0.65, 0.0))
# Reconciliation -> DB (đi hành lang phải x=17.75 vòng xuống đáy)
ortho_arrow(ax, [(17.5, 6.6), (17.78, 6.6), (17.78, 1.12), (17.5, 1.12)], "", color=GREEN)

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_11_lending"))
