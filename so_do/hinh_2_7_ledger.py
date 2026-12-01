# -*- coding: utf-8 -*-
"""Hình 2.12 — Sơ đồ Double-Entry Ledger (Sổ cái kế toán kép :8084)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 14.8
fig, ax = new_fig(W, H)

# ---- HÀNG TRÊN: PAYMENT -> RABBITMQ -> LEDGER
box(ax, 0.4, 12.6, 5.0, 1.55, ("Payment Service (:8083)", "Outbox TransactionCompleted"), "proc")
box(ax, 6.4, 12.6, 5.2, 1.55, ("RabbitMQ (:5672)", "wallet.transaction.events"), "data")
box(ax, 12.6, 12.6, 5.0, 1.55, ("Ledger Service (:8084)", "Idempotency event_id"), "proc")

arrow(ax, 5.4, 13.37, 6.4, 13.37, "", color=NAVY)
arrow(ax, 11.6, 13.37, 12.6, 13.37, "", color=NAVY)

# ---- JOURNAL ENTRY
box(ax, 2.2, 9.3, 13.6, 2.05,
    ("Journal Entry (Chứng từ bất biến - Append-Only)",
     "id | transaction_ref | reference_number (UNIQUE) | status = POSTED",
     "Bất biến kế toán: Tổng Nợ (Debit) = Tổng Có (Credit)"), "proc")
ortho_arrow(ax, [(15.1, 12.6), (15.1, 11.95), (9.0, 11.95), (9.0, 11.35)],
            "Ghi chứng từ", color=NAVY, label_pos=(12.2, 11.95))

# ---- DEBIT & CREDIT SIDES
box(ax, 0.5, 5.7, 7.6, 2.20,
    ("Bút toán Nợ (DEBIT Side)",
     "Tài khoản: SENDER_WALLET (Ví gửi)",
     "Loại: DEBIT · Số tiền: 250.000 VND"), "data")
box(ax, 9.9, 5.7, 7.6, 2.20,
    ("Bút toán Có (CREDIT Side)",
     "Tài khoản: RECEIVER_WALLET (Ví nhận)",
     "Loại: CREDIT · Số tiền: 250.000 VND"), "data")

ortho_arrow(ax, [(6.8, 9.3), (6.8, 8.6), (4.3, 8.6), (4.3, 7.9)], "DEBIT", color=GREEN, label_pos=(5.3, 8.6))
ortho_arrow(ax, [(11.2, 9.3), (11.2, 8.6), (13.7, 8.6), (13.7, 7.9)], "CREDIT", color=GREEN, label_pos=(12.7, 8.6))

# ---- POSTINGS
box(ax, 0.5, 2.9, 7.6, 1.85,
    ("Ledger Posting #1", "journal_id (FK) | account_id | DEBIT | posted_at"), "data")
box(ax, 9.9, 2.9, 7.6, 1.85,
    ("Ledger Posting #2", "journal_id (FK) | account_id | CREDIT | posted_at"), "data")

arrow(ax, 4.3, 5.7, 4.3, 4.75, "", color=NAVY)
arrow(ax, 13.7, 5.7, 13.7, 4.75, "", color=NAVY)

# ---- BALANCE CHECK & DB + KAFKA
box(ax, 0.5, 0.4, 7.8, 1.60,
    ("Kiểm tra cân bằng & Lưu DB",
     "Delta = Sum(Debit) - Sum(Credit) = 0",
     "Lưu ewallet_ledger_db (:5436)"), "data")
box(ax, 9.7, 0.4, 7.8, 1.60,
    ("Kafka Event sau Commit",
     "Topic: banking.ledger.journal-posted.v1",
     "-> Reconciliation Service (:8088)"), "data")

ortho_arrow(ax, [(4.3, 2.9), (4.3, 2.0)], "", color=GREEN)
ortho_arrow(ax, [(13.7, 2.9), (13.7, 2.4), (6.5, 2.4), (6.5, 2.0)], "", color=GREEN)
arrow(ax, 8.3, 1.20, 9.7, 1.20, "Publish", color=GRAY, ls=(0, (4, 3)), off=(0.0, 0.25))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_7_ledger"))
