# -*- coding: utf-8 -*-
"""Hình 0.1 — Sơ đồ kiến trúc toàn bộ hệ thống Sen Hồng Bank (21 microservices · 10 ngôn ngữ · 36 container)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, seg, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.4, 24.8
fig, ax = new_fig(W, H)

# ---- TẦNG 1: KHÁCH HÀNG (CLIENT)
zone(ax, 0.35, 22.35, 17.7, 2.10, "TẦNG KHÁCH HÀNG (CLIENT)", GREEN)
box(ax, 0.65, 22.55, 5.4, 1.45,
    ("Ứng dụng Flutter Sen Hồng Bank", "75 màn hình · Clean Architecture", "Chủ đề Liquid Glass"), "proc")
box(ax, 6.45, 22.55, 5.1, 1.45,
    ("eKYC SDK Native (ekyc_sdk)", "CameraX/AVFoundation · Anti-inject", "JMRTD/CoreNFC · Fast SFI · CSCA PA"), "data")
box(ax, 11.95, 22.55, 5.8, 1.45,
    ("React Teller Portal :5173", "69 components · Vite + TypeScript", "Maker-Checker · FX · AML · VAS · PKI"), "proc")

# ---- TẦNG 2: CỔNG EDGE (API GATEWAY)
zone(ax, 0.35, 19.55, 17.7, 2.05, "TẦNG CỔNG (EDGE)", CRIMSON)
box(ax, 1.85, 19.75, 14.7, 1.35,
    ("API GATEWAY :8080 — Spring Cloud Gateway (48 Routes)",
     "JWT Filter · Blacklist Redis · Rate Limit · Gỡ X-User-* · Resilience4j"), "err")

arrow(ax, 5.10, 22.55, 5.90, 21.10, "HTTPS / WSS", color=NAVY, off=(0.0, 0.0))
arrow(ax, 9.00, 22.55, 9.00, 21.10, "AES/RSA", color=GREEN, off=(0.75, 0.0))
arrow(ax, 14.85, 22.55, 13.0, 21.10, "HTTPS", color=NAVY, off=(0.65, 0.0))

# Thanh bus phân phối từ Gateway qua hành lang trái/phải
seg(ax, 9.20, 19.75, 9.20, 19.20, NAVY)
seg(ax, 0.18, 19.20, 18.22, 19.20, NAVY)

# ---- TẦNG 3: DỊCH VỤ AI & eKYC ĐÃ TÁCH RIÊNG
zone(ax, 0.35, 14.95, 17.7, 3.90, "TẦNG eKYC (TÁCH LỚP) & CHATBOT AI (GPU GTX 1650)", GREEN)
box(ax, 0.65, 16.80, 5.3, 1.60,
    ("ekyc-service (:8091 · Java)",
     "/session · /verify · /face-verify", "Hybrid RSA/AES · Audit · Outbox"), "proc")
box(ax, 6.65, 16.80, 5.5, 1.60,
    ("ai-inference-service (:50051)",
     "Stateless ONNX GPU (ekyc-internal-net)", "SCRFD · MiniFASNetV2 · ArcFace · OCR"), "data")
box(ax, 12.75, 16.80, 5.0, 1.60,
    ("chatbot-service (:8000 · Python)",
     "Dispatch 7 tầng · onnx_embedder", "Hybrid RRF + CRAG-lite (hit@4 85,6%)"), "data")

ortho_arrow(ax, [(0.18, 19.20), (0.18, 17.60), (0.65, 17.60)], "", color=NAVY)
ortho_arrow(ax, [(18.22, 19.20), (18.22, 17.60), (17.75, 17.60)], "", color=NAVY)
arrow(ax, 5.95, 17.60, 6.65, 17.60, "gRPC", color=NAVY, off=(0.0, 0.25))

box(ax, 0.65, 15.15, 2.55, 1.10, ("Postgres eKYC", ":5440 · Audit"), "data")
box(ax, 3.40, 15.15, 2.55, 1.10, ("Redis db 2", "Nonce · 900s"), "ext")
box(ax, 6.65, 15.15, 5.50, 1.10, ("MinIO S3 (:9000)", "Bucket ekyc-documents · Ảnh eKYC"), "data")
box(ax, 12.75, 15.15, 2.65, 1.10, ("pgvector :5438", "384-d · Cache"), "data")
box(ax, 15.60, 15.15, 2.15, 1.10, ("Gemini API", "Ngoài · 3-key"), "ext")

arrow(ax, 1.92, 16.80, 1.92, 16.25, "", color=GREEN)
arrow(ax, 4.67, 16.80, 4.67, 16.25, "", color=GRAY, ls=(0, (4, 3)))
arrow(ax, 5.95, 16.80, 7.60, 16.25, "", color=GREEN)
arrow(ax, 9.80, 16.25, 9.80, 16.80, "Presigned", color=GRAY, ls=(0, (4, 3)), off=(0.85, 0.0))
arrow(ax, 14.07, 16.80, 14.07, 16.25, "", color=GREEN)
arrow(ax, 16.67, 16.80, 16.67, 16.25, "", color=CRIMSON, ls=(0, (4, 3)))

# ---- TẦNG 4: LÕI GIAO DỊCH — 5 CORE SERVICES JAVA SPRING BOOT
zone(ax, 0.35, 10.80, 17.7, 3.70, "TẦNG LÕI GIAO DỊCH — 5 CORE SERVICES JAVA SPRING BOOT", NAVY)
seg(ax, 0.18, 17.57, 0.18, 14.00, NAVY)
seg(ax, 0.18, 14.00, 16.17, 14.00, NAVY)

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
    box(ax, cx, 12.25, 3.30, 1.45, ctxt, "proc")
    box(ax, cx, 10.98, 3.30, 0.95, dtxt, "data")
    arrow(ax, cx + 1.65, 14.00, cx + 1.65, 13.70, "", color=NAVY)
    arrow(ax, cx + 1.65, 12.25, cx + 1.65, 11.93, "", color=GREEN)

arrow(ax, 7.50, 12.97, 7.35, 12.97, "", color=NAVY)

# ---- TẦNG 5A: 5 DỊCH VỤ POLYGLOT THẺ, RỦI RO & TÍN DỤNG (GO · RUST · .NET 9)
zone(ax, 0.35, 6.75, 17.7, 3.60, "TẦNG POLYGLOT 1 — THẺ, RỦI RO, ĐỐI SOÁT & TÍN DỤNG (GO · RUST · .NET 9)", NAVY)
seg(ax, 0.18, 14.00, 0.18, 9.85, NAVY)
seg(ax, 18.22, 17.57, 18.22, 9.85, NAVY)
seg(ax, 0.18, 9.85, 18.22, 9.85, NAVY)

poly_info = [
    ("risk-limit-service", "Go :8086 · gRPC :9191", "Rule động · Velocity"),
    ("card-service", "Go :8087 · gRPC :9292", "Vòng đời thẻ"),
    ("card-auth-switch", "Rust :8093 · gRPC :9393", "ISO 8583 · Luhn"),
    ("reconciliation", ".NET 9 :8088", "Đối soát EOD NAPAS"),
    ("lending-service", ".NET 9 :8089", "Vay · Lịch trả · CIC"),
]
for cx, ptxt in zip(core_xs, poly_info):
    box(ax, cx, 8.15, 3.30, 1.40, ptxt, "proc")
    arrow(ax, cx + 1.65, 9.85, cx + 1.65, 9.55, "", color=NAVY)

arrow(ax, 7.35, 8.85, 7.50, 8.85, "", color=NAVY)

box(ax, 0.60, 6.92, 17.10, 0.95,
    ("PostgreSQL Polyglot (:5439) — 5 Database tách user độc lập",
     "ewallet_risk_db | ewallet_card_db | ewallet_reconciliation_db | ewallet_lending_db | savings_db"), "data")
for cx in core_xs:
    if cx != 7.50:
        arrow(ax, cx + 1.65, 8.15, cx + 1.65, 7.87, "", color=GREEN)

# ---- TẦNG 5B: 6 DỊCH VỤ POLYGLOT THẾ HỆ MỚI (NODE/TS · RUBY · PHP · ELIXIR · RUST · KOTLIN)
zone(ax, 0.35, 3.45, 17.7, 2.95, "TẦNG POLYGLOT 2 — 6 DỊCH VỤ MỞ RỘNG (NODE/TS · RUBY · PHP · ELIXIR · RUST · KOTLIN)", NAVY)
p2_xs = [0.55, 3.42, 6.29, 9.16, 12.03, 14.90]
p2_info = [
    ("fx-remittance", "Node/TS :8094", "SWIFT · Cockroach"),
    ("aml-compliance", "Ruby :8095", "AML · MongoDB"),
    ("lifestyle-vas", "PHP 8.3 :8096", "VAS · MariaDB"),
    ("realtime-chat", "Elixir :8097", "WS · Presence"),
    ("crypto-signing", "Rust :8098/9494", "Ed25519 · OTP"),
    ("savings-wealth", "Kotlin :8099", "Tiết kiệm · Lãi"),
]
for px, ptxt in zip(p2_xs, p2_info):
    box(ax, px, 4.70, 2.75, 1.35, ptxt, "proc")
box(ax, 0.55, 3.62, 2.75, 0.85, ("Cockroach :26257", "SERIALIZABLE"), "data")
box(ax, 3.42, 3.62, 2.75, 0.85, ("MongoDB :27017", "AML Cases"), "data")
box(ax, 6.29, 3.62, 2.75, 0.85, ("MariaDB :3306", "VAS Orders"), "data")
box(ax, 9.16, 3.62, 8.49, 0.85,
    ("Phoenix PubSub (:8097) · Ed25519/TOTP (:9494)", "Postgres Polyglot :5439 (savings_db)"), "ext")
for px in p2_xs[:3]:
    arrow(ax, px + 1.375, 4.70, px + 1.375, 4.47, "", color=GREEN)

# ---- TẦNG 6: HẠ TẦNG CHUNG (DOCKER COMPOSE 36 CONTAINERS)
zone(ax, 0.35, 0.25, 17.7, 2.85, "HẠ TẦNG CHUNG (DOCKER COMPOSE — 36 CONTAINERS)", GRAY)
seg(ax, 9.20, 3.45, 9.20, 2.65, GRAY, ls=(0, (4, 3)))
seg(ax, 0.55, 2.65, 17.85, 2.65, GRAY, ls=(0, (4, 3)))

infra_boxes = [
    (0.55, 4.15, ("Apache Kafka :9092 (KRaft)", "balance-changed.v1", "lifecycle.v1 · card.*")),
    (4.95, 4.15, ("RabbitMQ :5672 (UI :15672)", "wallet.transaction.events", "DLQ · Outbox Worker")),
    (9.35, 4.15, ("Redis :6379", "Distributed lock · Blacklist", "OTP · Velocity · eKYC")),
    (13.75, 4.15, ("MinIO S3 (:9000 / :9001)", "Bucket ekyc-documents", "Presigned URL nội bộ")),
]
for ix, iw, itxt in infra_boxes:
    box(ax, ix, 0.45, iw, 1.85, itxt, "ext")
    arrow(ax, ix + iw / 2.0, 2.65, ix + iw / 2.0, 2.30, "", color=GRAY, ls=(0, (4, 3)))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_0_1_architecture"))
