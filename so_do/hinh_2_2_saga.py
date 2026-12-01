# -*- coding: utf-8 -*-
"""Hình 2.9 — Sơ đồ Saga Orchestration chuyển tiền P2P (PaymentSagaOrchestrator)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.0, 14.2
fig, ax = new_fig(W, H)

# ---- ORCHESTRATOR
box(ax, 5.0, 12.4, 8.0, 1.40,
    ("PaymentSagaOrchestrator", "Payment Service (:8083) · Idempotency Redis"), "proc")

# ---- BƯỚC 0: RISK CHECK & WALLET RESOLVE
box(ax, 0.4, 9.6, 4.9, 1.65, ("B0: Kiểm tra & Khởi tạo", "RiskCheckPort", "Outbox PENDING"), "proc")
box(ax, 6.4, 9.6, 5.0, 1.65, ("Risk Limit Service", "Go · gRPC :9191", "(Shadow / Enforce)"), "ext")
box(ax, 12.4, 9.6, 4.8, 1.65, ("Wallet Service", "gRPC :9090", "GetWalletByUserId"), "data")

arrow(ax, 7.2, 12.4, 2.85, 11.25, "Bắt đầu Saga", color=NAVY, off=(-0.85, 0.12))
arrow(ax, 5.3, 10.42, 6.4, 10.42, "gRPC", color=GRAY, ls=(0, (4, 3)), off=(0.0, 0.25))
ortho_arrow(ax, [(2.85, 9.6), (2.85, 9.05), (14.8, 9.05), (14.8, 9.6)],
            "Resolve ví nguồn / đích", color=NAVY, label_pos=(8.9, 9.05))

# ---- BƯỚC 1: DEBIT WALLET
box(ax, 0.4, 6.4, 4.9, 1.65, ("B1: DEBIT_WALLET", "Khấu trừ ví nguồn", "Trạng thái: DEBITED"), "proc")
box(ax, 6.4, 6.4, 5.0, 1.65, ("Wallet Service", "gRPC DebitWallet", "SELECT FOR UPDATE"), "data")
box(ax, 12.4, 6.4, 4.8, 1.65, ("Ví nguồn đã trừ tiền", "Ghi nhận DEBITED", "Sẵn sàng bước Credit"), "proc")

arrow(ax, 2.85, 9.6, 2.85, 8.05, "B1: Debit", color=NAVY, off=(-0.65, 0.0))
arrow(ax, 5.3, 7.22, 6.4, 7.22, "gRPC", color=NAVY, off=(0.0, 0.25))
arrow(ax, 11.4, 7.22, 12.4, 7.22, "OK", color=GREEN, off=(0.0, 0.25))

# ---- BƯỚC 2: CREDIT WALLET
box(ax, 0.4, 3.4, 4.9, 1.65, ("B2: CREDIT_WALLET", "Cộng tiền ví đích"), "proc")
box(ax, 6.4, 3.4, 5.0, 1.65, ("Wallet Service", "gRPC CreditWallet", "+Số tiền giao dịch"), "data")
box(ax, 12.4, 3.4, 4.8, 1.65, ("SUCCESS & Outbox", "TransactionCompleted", "-> Kafka / RabbitMQ"), "data")

arrow(ax, 2.85, 6.4, 2.85, 5.05, "B2: Credit", color=NAVY, off=(-0.70, 0.0))
arrow(ax, 5.3, 4.22, 6.4, 4.22, "gRPC", color=NAVY, off=(0.0, 0.25))
arrow(ax, 11.4, 4.22, 12.4, 4.22, "OK", color=GREEN, off=(0.0, 0.25))

# ---- COMPENSATE (Auto-Reversal khi B2 lỗi/timeout)
box(ax, 4.8, 0.45, 8.2, 1.65,
    ("AUTO-REVERSAL (COMPENSATE)",
     "gRPC Credit hoàn tiền ví nguồn · Trạng thái REVERSED + Outbox"), "err")
arrow(ax, 8.9, 3.4, 8.9, 2.1, "Credit lỗi / timeout", color=CRIMSON, ls=(0, (4, 3)), off=(-1.25, 0.0))
ortho_arrow(ax, [(13.0, 1.27), (17.65, 1.27), (17.65, 7.22), (17.2, 7.22)],
            "Hoàn tiền ví gửi", color=CRIMSON, ls=(0, (4, 3)), label_pos=(15.3, 1.27))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_2_saga"))
