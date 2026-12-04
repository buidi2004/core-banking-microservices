# -*- coding: utf-8 -*-
"""Hình 2.8 — Kiến trúc tổng thể hệ thống polyglot microservices Sen Hồng Bank (21 services · 10 ngôn ngữ)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, seg, save, NAVY, GREEN, GRAY

W, H = 18.0, 21.4
fig, ax = new_fig(W, H)

# ---- TẦNG 1: CLIENTS
box(ax, 0.5, 19.6, 5.1, 1.35, ("Mobile Flutter", "75 màn hình · ekyc_sdk native"), "proc")
box(ax, 6.45, 19.6, 5.1, 1.35, ("Web Teller Portal", "React :5173 · 69 components"), "proc")
box(ax, 12.4, 19.6, 5.1, 1.35, ("Đối tác ngoài", "NAPAS · VietQR · Gemini API"), "ext")

# ---- TẦNG 2: API GATEWAY
box(ax, 2.5, 17.2, 13.0, 1.40,
    ("API Gateway (:8080) — 48 Routes",
     "Spring Cloud Gateway · JWT · Rate Limit · Redis Blacklist · X-Internal-Key"), "proc")
arrow(ax, 3.05, 19.6, 5.5, 18.6, "HTTPS", color=NAVY, off=(-0.55, 0.0))
arrow(ax, 9.0, 19.6, 9.0, 18.6, "HTTPS", color=NAVY, off=(0.65, 0.0))
arrow(ax, 14.95, 19.6, 12.5, 18.6, "Webhook", color=GRAY, ls=(0, (4, 3)), off=(0.65, 0.0))

seg(ax, 9.0, 17.2, 9.0, 16.75, NAVY)
seg(ax, 0.25, 16.75, 17.75, 16.75, NAVY)

# ---- TẦNG 3: 5 CORE JAVA SERVICES
zone(ax, 0.45, 13.40, 17.1, 2.95, "TẦNG LÕI JAVA SPRING BOOT (5 CORE SERVICES)", NAVY)
seg(ax, 0.25, 16.75, 0.25, 15.85, NAVY)
seg(ax, 0.25, 15.85, 15.775, 15.85, NAVY)

core_xs = [0.70, 4.05, 7.40, 10.75, 14.10]
cores = [
    ("Identity", ":8081", "User · KYC · OTP"),
    ("Wallet", ":8082 · gRPC :9090", "Lock · Hạn mức"),
    ("Payment", ":8083", "Saga · Outbox"),
    ("Ledger", ":8084", "Sổ cái kép"),
    ("Notification", ":8085", "STOMP · FCM · SMS"),
]
for cx, ctext in zip(core_xs, cores):
    box(ax, cx, 13.60, 3.15, 1.80, ctext, "proc")
    arrow(ax, cx + 1.575, 15.85, cx + 1.575, 15.40, "", color=NAVY)

# ---- TẦNG 4: DỊCH VỤ AI & eKYC
zone(ax, 0.45, 10.00, 17.1, 2.95, "TẦNG DỊCH VỤ AI & ĐỊNH DANH eKYC", NAVY)
box(ax, 0.75, 10.25, 5.0, 1.85, ("eKYC Service (:8091)", "Java · MinIO · Audit", "Native Camera/NFC"), "proc")
box(ax, 6.75, 10.25, 5.0, 1.85, ("AI Inference (:50051)", "Python GPU gRPC", "SCRFD · MiniFAS · ArcFace"), "proc")
box(ax, 12.55, 10.25, 4.7, 1.85, ("Chatbot AI (:8000)", "Dispatch 7 tầng · ONNX", "RAG pgvector · JeV"), "proc")

ortho_arrow(ax, [(0.25, 15.85), (0.25, 12.45), (3.25, 12.45), (3.25, 12.10)], "", color=NAVY)
ortho_arrow(ax, [(17.75, 16.75), (17.75, 12.45), (14.90, 12.45), (14.90, 12.10)], "", color=NAVY)
arrow(ax, 5.75, 11.17, 6.75, 11.17, "gRPC", color=NAVY, off=(0.0, 0.25))

# ---- TẦNG 5A: 5 DỊCH VỤ POLYGLOT 1 (GO · RUST · .NET 9)
zone(ax, 0.45, 6.75, 17.1, 2.85, "TẦNG POLYGLOT 1 — THẺ, RỦI RO, ĐỐI SOÁT & TÍN DỤNG (GO · RUST · .NET 9)", NAVY)
poly_xs = [0.65, 4.00, 7.55, 10.90, 14.25]
polys = [
    ("Risk Limit", "Go :8086", "gRPC :9191"),
    ("Card Service", "Go :8087", "gRPC :9292"),
    ("Card Switch", "Rust :8093", "gRPC :9393"),
    ("Reconciliation", ".NET 9 :8088", "Đối soát EOD"),
    ("Lending", ".NET 9 :8089", "Vay · CIC 1–5"),
]
for px, ptext in zip(poly_xs, polys):
    box(ax, px, 6.95, 3.05, 1.85, ptext, "proc")

ortho_arrow(ax, [(0.25, 12.45), (0.25, 9.15), (2.175, 9.15), (2.175, 8.80)], "", color=NAVY)
ortho_arrow(ax, [(0.25, 9.15), (5.525, 9.15), (5.525, 8.80)], "", color=NAVY)
ortho_arrow(ax, [(17.75, 12.45), (17.75, 9.15), (15.775, 9.15), (15.775, 8.80)], "", color=NAVY)
ortho_arrow(ax, [(17.75, 9.15), (12.425, 9.15), (12.425, 8.80)], "", color=NAVY)
arrow(ax, 7.05, 7.87, 7.55, 7.87, "", color=NAVY)

# ---- TẦNG 5B: 6 DỊCH VỤ POLYGLOT 2 (NODE/TS · RUBY · PHP · ELIXIR · RUST · KOTLIN)
zone(ax, 0.45, 3.60, 17.1, 2.75, "TẦNG POLYGLOT 2 — 6 DỊCH VỤ MỞ RỘNG (NODE/TS · RUBY · PHP · ELIXIR · RUST · KOTLIN)", NAVY)
p2_xs = [0.65, 3.43, 6.21, 8.99, 11.77, 14.55]
p2s = [
    ("FX Remit", "Node/TS :8094", "CockroachDB"),
    ("AML Screen", "Ruby :8095", "MongoDB"),
    ("Lifestyle VAS", "PHP 8.3 :8096", "MariaDB"),
    ("Realtime Chat", "Elixir :8097", "WebSocket"),
    ("Crypto OTP", "Rust :8098", "gRPC :9494"),
    ("Savings", "Kotlin :8099", "Tiết kiệm"),
]
for px, ptext in zip(p2_xs, p2s):
    box(ax, px, 3.80, 2.65, 1.75, ptext, "proc")

# ---- BUS HẠ TẦNG CHUNG
seg(ax, 9.0, 3.60, 9.0, 3.25, GRAY, ls=(0, (4, 3)))
seg(ax, 0.25, 3.25, 17.75, 3.25, GRAY, ls=(0, (4, 3)))

# ---- TẦNG 6: BROKERS & STORAGE
zone(ax, 0.45, 0.35, 17.1, 2.55, "HẠ TẦNG DỮ LIỆU & MESSAGE BROKERS (DATABASE-PER-SERVICE)", GRAY)
infra_xs = [0.70, 5.05, 9.40, 13.75]
infras = [
    ("PostgreSQL + pgvector", ":5433–5440 (11 DB)"),
    ("Cockroach/Mongo/Maria", ":26257 · :27017 · :3306"),
    ("Kafka + RabbitMQ", ":9092 · :5672 (Dual-Broker)"),
    ("Redis + MinIO S3", ":6379 · :9000"),
]
for ix, itext in zip(infra_xs, infras):
    box(ax, ix, 0.60, 3.55, 1.70, itext, "data")
    arrow(ax, ix + 1.775, 3.25, ix + 1.775, 2.30, "", color=GRAY, ls=(0, (4, 3)))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_1_architecture"))
