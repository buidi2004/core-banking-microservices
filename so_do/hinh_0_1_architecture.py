# -*- coding: utf-8 -*-
"""Hình 0.1 — Sơ đồ kiến trúc toàn bộ hệ thống Sen Hồng Bank (đầy đủ 14+ microservices & tách lớp eKYC)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, seg, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.4, 21.8
fig, ax = new_fig(W, H)

# ---- TẦNG 1: KHÁCH HÀNG (CLIENT)
zone(ax, 0.35, 19.35, 17.7, 2.10, "TẦNG KHÁCH HÀNG (CLIENT)", GREEN)
box(ax, 0.65, 19.55, 5.4, 1.45,
    ("Ứng dụng Flutter Sen Hồng Bank", "73 màn hình · Clean Architecture", "Chủ đề Liquid Glass"), "proc")
box(ax, 6.45, 19.55, 5.1, 1.45,
    ("eKYC SDK nội bộ (ekyc_sdk)", "chip_reader · dg13/mrz", "liveness · hybrid crypto"), "data")
box(ax, 11.95, 19.55, 5.8, 1.45,
    ("React Teller Portal :5173", "Vite + TypeScript", "Nạp quầy Maker-Checker 2 cấp"), "proc")

# ---- TẦNG 2: CỔNG EDGE (API GATEWAY)
zone(ax, 0.35, 16.55, 17.7, 2.05, "TẦNG CỔNG (EDGE)", CRIMSON)
box(ax, 1.85, 16.75, 14.7, 1.35,
    ("API GATEWAY :8080 — Spring Cloud Gateway",
     "JWT Filter · Blacklist Redis · Rate Limit · Route :80xx · Tiêm X-Internal-Key"), "err")

arrow(ax, 5.10, 19.55, 5.90, 18.10, "HTTPS / WSS", color=NAVY, off=(0.0, 0.0))
arrow(ax, 9.00, 19.55, 9.00, 18.10, "AES/RSA", color=GREEN, off=(0.75, 0.0))
arrow(ax, 14.85, 19.55, 13.0, 18.10, "HTTPS", color=NAVY, off=(0.65, 0.0))

# Thanh bus phân phối từ Gateway qua hành lang trái/phải
seg(ax, 9.20, 16.75, 9.20, 16.20, NAVY)
seg(ax, 0.18, 16.20, 18.22, 16.20, NAVY)

# ---- TẦNG 3: DỊCH VỤ AI & eKYC ĐÃ TÁCH RIÊNG
zone(ax, 0.35, 11.95, 17.7, 3.90, "TẦNG eKYC (ĐÃ TÁCH TỪ ekyc-ai-service) & CHATBOT AI (GPU GTX 1650)", GREEN)
box(ax, 0.65, 13.80, 5.3, 1.60,
    ("ekyc-service (:8091 · Java)",
     "/session · /verify · /face-verify", "Hybrid RSA/AES · Audit · Outbox"), "proc")
box(ax, 6.65, 13.80, 5.5, 1.60,
    ("ai-inference-service (:50051 / :8900)",
     "Stateless ONNX GPU (ekyc-internal-net)", "SCRFD · MiniFASNetV2 · ArcFace · OCR"), "data")
box(ax, 12.75, 13.80, 5.0, 1.60,
    ("chatbot-service (:8000 · Python)",
     "Dispatch 7 tầng (JeV -> ReAct -> RAG)", "Hybrid RRF + CRAG-lite (hit@4 85,6%)"), "data")

# Tuyến nối từ Gateway vào ekyc-service và chatbot-service
ortho_arrow(ax, [(0.18, 16.20), (0.18, 14.60), (0.65, 14.60)], "", color=NAVY)
ortho_arrow(ax, [(18.22, 16.20), (18.22, 14.60), (17.75, 14.60)], "", color=NAVY)
arrow(ax, 5.95, 14.60, 6.65, 14.60, "gRPC", color=NAVY, off=(0.0, 0.25))

# Kho dữ liệu riêng của tầng AI & eKYC (y = 12.15..13.25)
box(ax, 0.65, 12.15, 2.55, 1.10, ("Postgres eKYC", ":5440 · Audit"), "data")
box(ax, 3.40, 12.15, 2.55, 1.10, ("Redis db 2", "Nonce · 900s"), "ext")
box(ax, 6.65, 12.15, 5.50, 1.10, ("MinIO S3 (:9000)", "Bucket ekyc-documents · Ảnh eKYC"), "data")
box(ax, 12.75, 12.15, 2.65, 1.10, ("pgvector :5438", "384-d · Cache"), "data")
box(ax, 15.60, 12.15, 2.15, 1.10, ("Gemini API", "Ngoài · 3-key"), "ext")

arrow(ax, 1.92, 13.80, 1.92, 13.25, "", color=GREEN)
arrow(ax, 4.67, 13.80, 4.67, 13.25, "", color=GRAY, ls=(0, (4, 3)))
arrow(ax, 5.95, 13.80, 7.60, 13.25, "", color=GREEN)
arrow(ax, 9.80, 13.25, 9.80, 13.80, "Presigned", color=GRAY, ls=(0, (4, 3)), off=(0.85, 0.0))
arrow(ax, 14.07, 13.80, 14.07, 13.25, "", color=GREEN)
arrow(ax, 16.67, 13.80, 16.67, 13.25, "", color=CRIMSON, ls=(0, (4, 3)))

# ---- TẦNG 4: LÕI GIAO DỊCH — 5 CORE SERVICES JAVA SPRING BOOT
zone(ax, 0.35, 7.80, 17.7, 3.70, "TẦNG LÕI GIAO DỊCH — 5 CORE SERVICES JAVA SPRING BOOT", NAVY)
seg(ax, 0.18, 14.57, 0.18, 11.00, NAVY)
seg(ax, 0.18, 11.00, 16.17, 11.00, NAVY)

core_xs = [0.60, 4.05, 7.50, 10.95, 14.40]
core_info = [
    ("identity-service", ":8081 · User · KYC", "BCrypt-12 · OTP"),
    ("wallet-service", ":8082 · gRPC :9090", "Pessimistic lock"),
    ("payment-service", ":8083 · Saga · Outbox", "Maker-Checker"),
    ("ledger-service", ":8084 · Double-entry", "JournalEntry"),
    ("notification-svc", ":8085 · STOMP · FCM", "SMS Banking"),
]
core_dbs = [
    ("PostgreSQL :5433", "identity · Flyway"),
    ("PostgreSQL :5434", "wallet · Flyway"),
    ("PostgreSQL :5435", "payment · Flyway"),
    ("PostgreSQL :5436", "ledger · Flyway"),
    ("PostgreSQL :5437", "notification · Flyway"),
]
for cx, ctxt, dtxt in zip(core_xs, core_info, core_dbs):
    box(ax, cx, 9.25, 3.30, 1.45, ctxt, "proc")
    box(ax, cx, 7.98, 3.30, 0.95, dtxt, "data")
    arrow(ax, cx + 1.65, 11.00, cx + 1.65, 10.70, "", color=NAVY)
    arrow(ax, cx + 1.65, 9.25, cx + 1.65, 8.93, "", color=GREEN)

# gRPC Wallet <-> Payment
arrow(ax, 7.50, 9.97, 7.35, 9.97, "", color=NAVY)

# ---- TẦNG 5: 5 DỊCH VỤ MỞ RỘNG POLYGLOT (GO · RUST · .NET 9)
zone(ax, 0.35, 3.65, 17.7, 3.70, "TẦNG DỊCH VỤ MỞ RỘNG POLYGLOT (GO · RUST · .NET 9)", NAVY)
seg(ax, 0.18, 11.00, 0.18, 6.85, NAVY)
seg(ax, 18.22, 14.57, 18.22, 6.85, NAVY)
seg(ax, 0.18, 6.85, 18.22, 6.85, NAVY)

poly_info = [
    ("risk-limit-service", "Go :8086 · gRPC :9191", "Rule động · Velocity"),
    ("card-service", "Go :8087 · gRPC :9292", "Vòng đời thẻ"),
    ("card-auth-switch", "Rust :8093 · gRPC :9393", "ISO 8583 · EMV · PIN"),
    ("reconciliation", ".NET 9 :8088", "Đối soát EOD NAPAS"),
    ("lending-service", ".NET 9 :8089", "Vay · Lịch trả · CIC"),
]
for cx, ptxt in zip(core_xs, poly_info):
    box(ax, cx, 5.15, 3.30, 1.40, ptxt, "proc")
    arrow(ax, cx + 1.65, 6.85, cx + 1.65, 6.55, "", color=NAVY)

arrow(ax, 7.35, 5.85, 7.50, 5.85, "", color=NAVY)

# Shared PostgreSQL Polyglot :5439
box(ax, 0.60, 3.82, 17.10, 1.00,
    ("PostgreSQL Polyglot (:5439) — 4 Database tách user độc lập",
     "ewallet_risk_db  |  ewallet_card_db  |  ewallet_reconciliation_db  |  ewallet_lending_db  (card-auth-switch stateless)"), "data")
for cx in core_xs:
    if cx != 7.50:  # card-auth-switch stateless
        arrow(ax, cx + 1.65, 5.15, cx + 1.65, 4.82, "", color=GREEN)

# ---- TẦNG 6: HẠ TẦNG CHUNG (DOCKER COMPOSE)
zone(ax, 0.35, 0.25, 17.7, 2.95, "HẠ TẦNG CHUNG (DOCKER COMPOSE)", GRAY)
seg(ax, 9.20, 3.65, 9.20, 2.72, GRAY, ls=(0, (4, 3)))
seg(ax, 0.55, 2.72, 17.85, 2.72, GRAY, ls=(0, (4, 3)))

infra_boxes = [
    (0.55, 4.15, ("Apache Kafka :9092 (KRaft)", "balance-changed.v1", "lifecycle.v1 · card.*")),
    (4.95, 4.15, ("RabbitMQ :5672 (UI :15672)", "wallet.transaction.events", "DLQ · Outbox Worker")),
    (9.35, 4.15, ("Redis :6379", "Distributed lock · Blacklist", "OTP · Velocity · eKYC")),
    (13.75, 4.15, ("MinIO S3 (:9000 / :9001)", "Bucket ekyc-documents", "Presigned URL nội bộ")),
]
for ix, iw, itxt in infra_boxes:
    box(ax, ix, 0.50, iw, 1.85, itxt, "ext")
    arrow(ax, ix + iw / 2.0, 2.72, ix + iw / 2.0, 2.35, "", color=GRAY, ls=(0, (4, 3)))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_0_1_architecture"))
