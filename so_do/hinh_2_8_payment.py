# -*- coding: utf-8 -*-
"""Hình 2.13 — Kiến trúc Payment Service (:8083) Saga & Transactional Outbox."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 13.4
fig, ax = new_fig(W, H)

# ---- CLIENT & GATEWAY
box(ax, 5.0, 11.6, 8.0, 1.35, ("Mobile App / Web Teller Portal", "POST /api/v1/payments/p2p · Idempotency-Key"), "proc")
box(ax, 5.0, 9.3, 8.0, 1.40, ("API Gateway (:8080)", "JWT Auth · Rate Limit · Trace ID"), "proc")
arrow(ax, 9.0, 11.6, 9.0, 10.7, "HTTPS", color=NAVY, off=(0.65, 0.0))

# ---- PAYMENT SERVICE & INTERNAL gRPC PARTNERS (1.2 cm gaps)
box(ax, 0.4, 5.6, 4.0, 2.10, ("Risk Limit Service", "Go · gRPC :9191", "RiskCheckPort"), "ext")
box(ax, 5.6, 5.5, 6.8, 2.30,
    ("Payment Service (:8083)",
     "PaymentSagaOrchestrator",
     "OutboxRelay (Polling 500 ms)",
     "INITIATED -> DEBITED -> SUCCESS"), "proc")
box(ax, 13.6, 5.6, 4.0, 2.10, ("Wallet Service", "gRPC :9090", "Get / Debit / Credit"), "ext")

arrow(ax, 9.0, 9.3, 9.0, 7.8, "", color=NAVY)
arrow(ax, 5.6, 6.65, 4.4, 6.65, "gRPC", color=GRAY, ls=(0, (4, 3)), off=(0.0, 0.25))
arrow(ax, 12.4, 6.65, 13.6, 6.65, "gRPC", color=NAVY, off=(0.0, 0.25))

# ---- TRANSACTIONAL OUTBOX DB (CÙNG TRANSACTION)
box(ax, 0.4, 2.9, 6.2, 1.75,
    ("Transactional Outbox (PostgreSQL :5435)",
     "transactions + outbox_events (cùng 1 DB TX)",
     "Đảm bảo Atomic, không mất sự kiện"), "data")

# ---- OUTBOX RELAY & BROKERS (HÀNG DƯỚI, KHE RỘNG)
box(ax, 0.4, 0.45, 5.8, 1.65,
    ("OutboxRelay (Polling 500 ms)",
     "At-least-once · Đánh dấu PUBLISHED"), "proc")
box(ax, 7.4, 0.45, 4.8, 1.65,
    ("Kafka (:9092)", "transaction.lifecycle.v1", "Event Stream"), "data")
box(ax, 13.0, 0.45, 4.6, 1.65,
    ("RabbitMQ (:5672)", "wallet.transaction.events", "Ledger & Notification"), "data")

ortho_arrow(ax, [(7.3, 5.5), (7.3, 5.0), (3.5, 5.0), (3.5, 4.65)],
            "Ghi cùng DB TX", color=GREEN, label_pos=(5.4, 5.0))
arrow(ax, 3.3, 2.9, 3.3, 2.10, "Poll", color=NAVY, off=(0.50, 0.0))

arrow(ax, 6.2, 1.25, 7.4, 1.25, "", color=NAVY)
ortho_arrow(ax, [(6.2, 1.75), (6.75, 1.75), (6.75, 2.55), (15.3, 2.55), (15.3, 2.10)],
            "Đẩy song song Dual-Broker", color=NAVY, label_pos=(11.2, 2.55))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_8_payment"))
