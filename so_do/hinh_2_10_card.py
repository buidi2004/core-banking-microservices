# -*- coding: utf-8 -*-
"""Hình 2.15 — Kiến trúc Card Service (:8087) & Rust Card Auth Switch (:8093)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 11.8
fig, ax = new_fig(W, H)

# ---- CLIENT & GATEWAY
box(ax, 5.0, 10.0, 8.0, 1.35, ("Mobile App / Teller Portal", "Phát hành · Khóa/Mở thẻ · Hạn mức · Đổi PIN"), "proc")
box(ax, 5.0, 7.6, 8.0, 1.40, ("API Gateway (:8080)", "Route /api/v1/cards/** · JWT Auth"), "proc")
arrow(ax, 9.0, 10.0, 9.0, 9.0, "HTTPS", color=NAVY, off=(0.65, 0.0))

# ---- CARD SERVICE (GO) & CARD AUTH SWITCH (RUST) & EXTERNAL (1.2 cm gaps)
box(ax, 0.4, 4.0, 5.4, 2.15,
    ("Card Service (Go :8087)",
     "gRPC Server :9292 · Vòng đời thẻ",
     "Hạn mức · Thẻ vật lý / ảo"), "proc")
box(ax, 7.0, 4.0, 5.6, 2.15,
    ("Card Auth Switch (Rust :8093)",
     "gRPC Server :9393 · Stateless",
     "ISO 8583 · Luhn · EMV · PIN Block"), "proc")
box(ax, 13.8, 4.0, 3.8, 2.15,
    ("NAPAS / Visa", "Mạng thẻ ngoài", "Authorization"), "ext")

ortho_arrow(ax, [(9.0, 7.6), (9.0, 6.85), (3.1, 6.85), (3.1, 6.15)], "", color=NAVY)
arrow(ax, 5.8, 5.07, 7.0, 5.07, "gRPC", color=NAVY, off=(0.0, 0.25))
arrow(ax, 12.6, 5.07, 13.8, 5.07, "ISO", color=GRAY, ls=(0, (4, 3)), off=(0.0, 0.25))

# ---- DATABASES & INFRA (ĐÁY)
box(ax, 0.4, 0.45, 5.2, 1.80, ("PostgreSQL Polyglot (:5439)", "Database: ewallet_card_db", "cards · card_limits"), "data")
box(ax, 6.4, 0.45, 5.2, 1.80, ("Kafka (:9092)", "banking.card.authorized.v1", "banking.card.status-changed.v1"), "data")
box(ax, 12.4, 0.45, 5.2, 1.80, ("Redis (:6379)", "Card Session · OTP · Cache"), "data")

arrow(ax, 3.0, 4.0, 3.0, 2.25, "pgxpool", color=GREEN, off=(0.70, 0.0))
ortho_arrow(ax, [(4.6, 4.0), (4.6, 3.15), (9.0, 3.15), (9.0, 2.25)], "Events", color=GRAY, ls=(0, (4, 3)), label_pos=(6.8, 3.15))
ortho_arrow(ax, [(9.8, 4.0), (9.8, 3.15), (15.0, 3.15), (15.0, 2.25)], "Session", color=NAVY, label_pos=(12.4, 3.15))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_10_card"))
