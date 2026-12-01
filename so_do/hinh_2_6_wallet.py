# -*- coding: utf-8 -*-
"""Hình 2.11 — Kiến trúc Wallet Service với gRPC (:9090) và Pessimistic Lock."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 12.8
fig, ax = new_fig(W, H)

# ---- CLIENTS & INTERNAL CALLERS
box(ax, 0.7, 10.8, 7.2, 1.45, ("Mobile App / Teller Portal", "REST API (Số dư · Lịch sử · Nạp/Rút)"), "proc")
box(ax, 9.6, 10.8, 7.8, 1.45, ("Payment Service (:8083)", "gRPC Client (Saga P2P · Giải ngân / Thu nợ)"), "proc")

# ---- API GATEWAY & WALLET SERVICE
box(ax, 0.7, 7.6, 7.2, 1.75, ("API Gateway (:8080)", "Xác thực JWT -> Tiêm X-User-Id"), "proc")
arrow(ax, 4.3, 10.8, 4.3, 9.35, "HTTPS", color=NAVY, off=(0.65, 0.0))

box(ax, 9.6, 7.6, 7.8, 1.75, ("Wallet Service (:8082 | gRPC :9090)", "Quản lý ví · Hạn mức · Khóa bi quan"), "proc")
arrow(ax, 7.9, 8.47, 9.6, 8.47, "REST", color=NAVY, off=(0.0, 0.25))
arrow(ax, 13.5, 10.8, 13.5, 9.35, "gRPC :9090 (Nội bộ)", color=NAVY, off=(1.45, 0.0))

# ---- TẦNG THỰC THI & LƯU TRỮ (y = 3.65..6.25)
box(ax, 0.7, 3.65, 5.1, 2.55,
    ("gRPC Service Methods", "GetWalletByUserId()", "DebitWallet()", "CreditWallet()", "CheckBalance()"), "data")
box(ax, 6.45, 3.65, 5.2, 2.55,
    ("Pessimistic Lock", "SELECT ... FOR UPDATE", "Redis Redlock phân tán", "Idempotency Key"), "proc")
box(ax, 12.3, 3.65, 5.1, 2.55,
    ("ewallet_wallet_db", "PostgreSQL :5434", "wallets · wallet_tx", "balance_limits"), "data")

ortho_arrow(ax, [(12.1, 7.6), (12.1, 6.9), (3.25, 6.9), (3.25, 6.2)], "", color=NAVY)
ortho_arrow(ax, [(12.1, 6.9), (9.05, 6.9), (9.05, 6.2)], "", color=NAVY)
arrow(ax, 14.85, 7.6, 14.85, 6.2, "ACID TX", color=GREEN, off=(0.75, 0.0))

# ---- REDIS & KAFKA (HÀNG DƯỚI)
box(ax, 0.7, 0.45, 8.0, 1.80,
    ("Kafka (:9092)", "Topic: banking.wallet.balance-changed.v1", "-> Notification (:8085) · Risk Limit (:8086)"), "data")
box(ax, 9.4, 0.45, 8.0, 1.80,
    ("Redis (:6379)", "Distributed Lock · Idempotency Cache", "Rate Limit"), "data")

# Mũi tên từ Wallet Service đi hành lang trái (x = 0.25) xuống Kafka (không cắt qua hộp giữa)
ortho_arrow(ax, [(9.6, 7.95), (8.6, 7.95), (8.6, 7.25), (0.25, 7.25), (0.25, 1.35), (0.7, 1.35)],
            "BalanceChangedEvent", color=GRAY, ls=(0, (4, 3)), label_pos=(2.3, 7.25))
arrow(ax, 9.05, 3.65, 13.4, 2.25, "Redlock", color=NAVY, off=(0.65, 0.12))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_6_wallet"))
