# -*- coding: utf-8 -*-
"""Hình 2.8 — Kiến trúc tổng thể hệ thống polyglot microservices Sen Hồng Bank."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, seg, save, NAVY, GREEN, GRAY

W, H = 18.0, 18.6
fig, ax = new_fig(W, H)

# ---- TẦNG 1: CLIENTS
box(ax, 0.5, 16.8, 5.1, 1.35, ("Mobile Flutter", "73 màn hình · ekyc_sdk"), "proc")
box(ax, 6.45, 16.8, 5.1, 1.35, ("Web Teller Portal", "React :5173 · Maker-Checker"), "proc")
box(ax, 12.4, 16.8, 5.1, 1.35, ("Đối tác ngoài", "NAPAS · VietQR · Gemini API"), "ext")

# ---- TẦNG 2: API GATEWAY
box(ax, 2.5, 14.4, 13.0, 1.40,
    ("API Gateway (:8080)",
     "Spring Cloud Gateway · JWT · Rate Limit · Redis Blacklist · X-Internal-Key"), "proc")
arrow(ax, 3.05, 16.8, 5.5, 15.8, "HTTPS", color=NAVY, off=(-0.55, 0.0))
arrow(ax, 9.0, 16.8, 9.0, 15.8, "HTTPS", color=NAVY, off=(0.65, 0.0))
arrow(ax, 14.95, 16.8, 12.5, 15.8, "Webhook", color=GRAY, ls=(0, (4, 3)), off=(0.65, 0.0))

# Bus phân phối từ Gateway (đưa thanh ngang vào BÊN TRONG từng zone để không cắt nhãn zone)
seg(ax, 9.0, 14.4, 9.0, 13.95, NAVY)
seg(ax, 0.25, 13.95, 17.75, 13.95, NAVY)

# ---- TẦNG 3: 5 CORE JAVA SERVICES (y = 10.6..13.5)
zone(ax, 0.45, 10.60, 17.1, 2.95, "TẦNG LÕI JAVA SPRING BOOT (5 CORE SERVICES)", NAVY)
# Thanh bus nội bộ của tầng 3 tại y = 13.05 (dưới nhãn zone)
seg(ax, 0.25, 13.95, 0.25, 13.05, NAVY)
seg(ax, 0.25, 13.05, 15.775, 13.05, NAVY)

core_xs = [0.70, 4.05, 7.40, 10.75, 14.10]
cores = [
    ("Identity", ":8081", "User · KYC · OTP"),
    ("Wallet", ":8082 · gRPC :9090", "Lock · Hạn mức"),
    ("Payment", ":8083", "Saga · Outbox"),
    ("Ledger", ":8084", "Sổ cái kép"),
    ("Notification", ":8085", "STOMP · FCM · SMS"),
]
for cx, ctext in zip(core_xs, cores):
    box(ax, cx, 10.80, 3.15, 1.80, ctext, "proc")
    arrow(ax, cx + 1.575, 13.05, cx + 1.575, 12.60, "", color=NAVY)

# ---- TẦNG 4: DỊCH VỤ AI & eKYC (y = 7.2..10.1)
zone(ax, 0.45, 7.20, 17.1, 2.95, "TẦNG DỊCH VỤ AI & ĐỊNH DANH eKYC", NAVY)
box(ax, 0.75, 7.45, 5.0, 1.85, ("eKYC Service (:8091)", "Tách từ ekyc-ai-service", "MinIO · Audit · FastCccd"), "proc")
box(ax, 6.75, 7.45, 5.0, 1.85, ("AI Inference (:50051)", "Tách từ ekyc-ai (:8900 GPU)", "SCRFD · MiniFAS · ArcFace"), "proc")
box(ax, 12.55, 7.45, 4.7, 1.85, ("Chatbot AI (:8000)", "Dispatch 7 tầng", "RAG pgvector · JeV"), "proc")

# Tuyến nối tầng 4 ở y = 9.65 (hoàn toàn nằm dưới nhãn zone y=10.15)
ortho_arrow(ax, [(0.25, 13.05), (0.25, 9.65), (3.25, 9.65), (3.25, 9.30)], "", color=NAVY)
ortho_arrow(ax, [(17.75, 13.95), (17.75, 9.65), (14.90, 9.65), (14.90, 9.30)], "", color=NAVY)
arrow(ax, 5.75, 8.37, 6.75, 8.37, "gRPC", color=NAVY, off=(0.0, 0.25))

# ---- TẦNG 5: DỊCH VỤ MỞ RỘNG POLYGLOT (y = 3.9..6.8)
zone(ax, 0.45, 3.95, 17.1, 2.85, "TẦNG DỊCH VỤ MỞ RỘNG POLYGLOT (GO · RUST · .NET 9)", NAVY)
poly_xs = [0.65, 4.00, 7.55, 10.90, 14.25]
polys = [
    ("Risk Limit", "Go :8086", "gRPC :9191"),
    ("Card Service", "Go :8087", "gRPC :9292"),
    ("Card Switch", "Rust :8093", "gRPC :9393"),
    ("Reconciliation", ".NET 9 :8088", "Đối soát EOD"),
    ("Lending", ".NET 9 :8089", "Vay · CIC 1–5"),
]
for px, ptext in zip(poly_xs, polys):
    box(ax, px, 4.15, 3.05, 1.85, ptext, "proc")

# Tuyến nối tầng 5 ở y = 6.35 (hoàn toàn dưới nhãn zone y=6.80)
ortho_arrow(ax, [(0.25, 9.65), (0.25, 6.35), (2.175, 6.35), (2.175, 6.00)], "", color=NAVY)
ortho_arrow(ax, [(0.25, 6.35), (5.525, 6.35), (5.525, 6.00)], "", color=NAVY)
ortho_arrow(ax, [(17.75, 9.65), (17.75, 6.35), (15.775, 6.35), (15.775, 6.00)], "", color=NAVY)
ortho_arrow(ax, [(17.75, 6.35), (12.425, 6.35), (12.425, 6.00)], "", color=NAVY)
arrow(ax, 7.05, 5.07, 7.55, 5.07, "", color=NAVY)

# ---- BUS HẠ TẦNG CHUNG (y = 3.58)
seg(ax, 9.0, 3.95, 9.0, 3.58, GRAY, ls=(0, (4, 3)))
seg(ax, 0.25, 3.58, 17.75, 3.58, GRAY, ls=(0, (4, 3)))

# ---- TẦNG 6: BROKERS & STORAGE (y = 1.9..3.2)
brokers = [
    (0.55, 3.95, ("Kafka :9092", "Event Stream KRaft")),
    (4.85, 3.95, ("RabbitMQ :5672", "Task Queue · DLQ")),
    (9.15, 3.95, ("Redis :6379", "Lock · Blacklist · OTP")),
    (13.45, 3.95, ("MinIO :9000", "Ảnh giấy tờ eKYC")),
]
for bx, bw, btext in brokers:
    box(ax, bx, 1.95, bw, 1.25, btext, "data")
    arrow(ax, bx + bw / 2.0, 3.58, bx + bw / 2.0, 3.20, "", color=GRAY, ls=(0, (4, 3)))

# ---- TẦNG 7: DATABASES (y = 0.2..1.45)
seg(ax, 0.25, 3.58, 0.25, 1.72, GREEN)
seg(ax, 17.75, 3.58, 17.75, 1.72, GREEN)
seg(ax, 0.25, 1.72, 17.75, 1.72, GREEN)

box(ax, 0.55, 0.20, 10.6, 1.25,
    ("PostgreSQL Core + AI (:5433–5438, :5440)",
     "Identity | Wallet | Payment | Ledger | Notify | pgvector | eKYC"), "data")
box(ax, 11.55, 0.20, 5.90, 1.25,
    ("PostgreSQL Polyglot (:5439)",
     "risk_db | card_db | recon_db | lending_db"), "data")

arrow(ax, 5.85, 1.72, 5.85, 1.45, "", color=GREEN)
arrow(ax, 14.50, 1.72, 14.50, 1.45, "", color=GREEN)

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_1_architecture"))
