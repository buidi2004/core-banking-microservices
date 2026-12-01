# -*- coding: utf-8 -*-
"""Hình 2.7 — Sơ đồ luồng người dùng mobile – web – backend (đã tách eKYC & bổ sung Polyglot)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, save, NAVY, GREEN, CRIMSON

W, H = 18.2, 19.4
fig, ax = new_fig(W, H)

# ---- TẦNG 1: MOBILE (y = 13.5..19.0)
zone(ax, 0.35, 13.55, 17.5, 5.45, "MOBILE — ỨNG DỤNG FLUTTER SEN HỒNG BANK (LUỒNG KHÁCH HÀNG)", GREEN)

row_mob = [
    (0.60, 2.35, ("Đăng nhập", "JWT · OTP · PIN", "BCrypt-12"), "proc"),
    (3.25, 2.35, ("Trang chủ", "Số dư · Dịch vụ", "4 Tab đáy"), "proc"),
    (5.90, 2.15, ("PK01", "Mức KYC"), "proc"),
    (8.35, 2.35, ("PK03", "Chụp CCCD", "OCR BAC/CAN"), "proc"),
    (11.00, 2.25, ("PK02", "Selfie +", "Liveness"), "proc"),
    (13.55, 2.20, ("PK04", "Quét NFC", "BAC / PACE"), "proc"),
    (16.05, 1.55, ("PK06", "Hồ sơ", "DG13"), "proc"),
]
for mx, mw, mtxt, mkind in row_mob:
    box(ax, mx, 16.85, mw, 1.60, mtxt, mkind)

for idx in range(len(row_mob) - 1):
    x1 = row_mob[idx][0] + row_mob[idx][1]
    x2 = row_mob[idx + 1][0]
    arrow(ax, x1, 17.65, x2, 17.65, "", color=GREEN)

box(ax, 3.00, 14.00, 2.75, 1.55, ("PK07", "Trợ lý AI Chatbot"), "data")
box(ax, 6.20, 14.00, 4.95, 1.55,
    ("Phản hồi Chatbot", "RAG (hit@4 85,6%) hoặc JeV (<10 ms)"), "proc")
box(ax, 12.00, 14.00, 5.45, 1.55,
    ("Giao dịch >= 10 triệu/lần", "hoặc >= 20 triệu/ngày (QĐ 2345)"), "err")

arrow(ax, 4.42, 16.85, 4.42, 15.55, "Hỏi AI", color=GREEN, off=(0.65, 0.0))
arrow(ax, 5.75, 14.77, 6.20, 14.77, "", color=GREEN)
arrow(ax, 14.65, 16.85, 14.65, 15.55, "So khớp mặt", color=GREEN, off=(0.95, 0.0))

# ---- TẦNG 2: WEB — TELLER PORTAL :5173 (y = 8.95..12.35, cách tầng 1 1.2cm)
zone(ax, 0.35, 8.95, 17.5, 3.35, "WEB — TELLER PORTAL :5173 (NỘP TIỀN QUẦY · MAKER-CHECKER · EOD)", NAVY)
web_steps = [
    (0.65, 2.55, ("Đăng nhập Teller", "GV · Kiểm soát")),
    (3.55, 2.55, ("Tạo phiếu nạp", "Maker (GDV)")),
    (6.45, 2.55, ("Duyệt 2 cấp", "Checker · KSV")),
    (9.35, 2.55, ("Thu tiền mặt", "Tại quầy giao dịch")),
    (12.25, 2.55, ("Két quỹ & EOD", "Hạn mức · Đối soát")),
    (15.15, 2.40, ("Biên nhận / Card", "Cấp chứng từ")),
]
for wx, ww, wtxt in web_steps:
    box(ax, wx, 9.60, ww, 1.75, wtxt, "proc")
for idx in range(len(web_steps) - 1):
    arrow(ax, web_steps[idx][0] + web_steps[idx][1], 10.47, web_steps[idx + 1][0], 10.47, "", color=NAVY)

# ---- TẦNG 3: BACKEND (y = 0.35..7.65, cách tầng 2 1.3cm)
zone(ax, 0.35, 0.35, 17.5, 7.25,
     "BACKEND — GATEWAY · 5 CORE JAVA · eKYC TÁCH LỚP · AI · 5 POLYGLOT", NAVY)

be_top = [
    (0.55, 2.15, ("gateway", ":8080", "JWT · Route"), "proc"),
    (2.90, 2.20, ("identity", ":8081", "KYC · OTP"), "proc"),
    (5.30, 2.20, ("wallet", ":8082", "gRPC :9090"), "proc"),
    (7.70, 2.20, ("payment", ":8083", "Saga · Outbox"), "proc"),
    (10.10, 2.20, ("ledger", ":8084", "Sổ cái kép"), "proc"),
    (12.50, 2.35, ("notification", ":8085", "STOMP · FCM"), "proc"),
    (15.05, 2.55, ("ekyc-service", ":8091 (tách eKYC)", "MinIO · Redis"), "data"),
]
for bx, bw, btxt, bkind in be_top:
    box(ax, bx, 4.95, bw, 1.75, btxt, bkind)

be_mid = [
    (0.55, 2.65, ("ai-inference", "gRPC :50051 GPU", "ONNX tách từ eKYC"), "data"),
    (3.40, 2.50, ("chatbot-svc", ":8000 · RAG", "7 tầng · JeV"), "data"),
    (6.10, 2.25, ("risk-limit", "Go :8086", "gRPC :9191"), "proc"),
    (8.55, 2.15, ("card-service", "Go :8087", "gRPC :9292"), "proc"),
    (10.90, 2.25, ("card-switch", "Rust :8093", "ISO 8583"), "proc"),
    (13.35, 2.15, ("reconcile", ".NET 9 :8088", "EOD Match"), "proc"),
    (15.70, 1.90, ("lending", ".NET 9 :8089", "Vay · CIC"), "proc"),
]
for bx, bw, btxt, bkind in be_mid:
    box(ax, bx, 2.40, bw, 1.75, btxt, bkind)

box(ax, 0.55, 0.55, 17.05, 1.35,
    ("Hạ tầng chung (Docker Compose)",
     "PostgreSQL Core (:5433–5437) · pgvector (:5438) · eKYC (:5440) · Polyglot (:5439, 4 DB)",
     "Apache Kafka (:9092) · RabbitMQ (:5672) · Redis (:6379) · MinIO (:9000)"), "ext")

# ---- LUỒNG LIÊN TẦNG (CHỈ ĐẶT NHÃN TRONG KHE HỞ GIỮA CÁC ZONE)
ortho_arrow(ax, [(0.60, 17.65), (0.16, 17.65), (0.16, 5.82), (0.55, 5.82)],
            "JWT / Auth", color=NAVY, label_pos=(1.10, 8.25))

ortho_arrow(ax, [(1.92, 9.60), (1.92, 8.25), (1.62, 8.25), (1.62, 6.70)],
            "HTTPS", color=NAVY, label_pos=(2.35, 8.25))
ortho_arrow(ax, [(7.72, 9.60), (7.72, 8.25), (8.80, 8.25), (8.80, 6.70)],
            "Maker->Checker", color=NAVY, label_pos=(8.25, 8.25))
ortho_arrow(ax, [(13.52, 9.60), (13.52, 8.25), (11.20, 8.25), (11.20, 6.70)],
            "Sổ cái kép", color=NAVY, label_pos=(12.35, 8.25))

# PK07 -> chatbot-service (nhãn ở khe y=12.95)
ortho_arrow(ax, [(3.00, 14.77), (0.26, 14.77), (0.26, 3.27), (3.40, 3.27)],
            "POST /chat", color=GREEN, label_pos=(1.55, 12.95))

# Mobile -> ekyc-service & payment (nhãn ở khe y=12.95 và bên phải khe y=8.25)
ortho_arrow(ax, [(17.15, 16.85), (17.15, 16.05), (18.04, 16.05), (18.04, 5.82), (17.60, 5.82)],
            "/session · /verify", color=GREEN, label_pos=(16.20, 12.95))
ortho_arrow(ax, [(17.45, 14.77), (17.94, 14.77), (17.94, 7.05), (9.15, 7.05), (9.15, 6.70)],
            "Chốt GD (QĐ 2345)", color=CRIMSON, ls=(0, (4, 3)), label_pos=(15.40, 8.25))

# ekyc-service -> ai-inference nội bộ (nhãn ở khe y=4.52)
ortho_arrow(ax, [(16.32, 4.95), (16.32, 4.52), (1.87, 4.52), (1.87, 4.15)],
            "gRPC :50051", color=GREEN, label_pos=(5.15, 4.52))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_7_user_flow"))
