# -*- coding: utf-8 -*-
"""Hình 2.14 — Kiến trúc Notification Service (:8085) WebSocket STOMP, FCM & SMS."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 12.2
fig, ax = new_fig(W, H)

# ---- EVENT BROKERS (TRÊN)
box(ax, 0.6, 10.1, 7.8, 1.50,
    ("Kafka (:9092)", "banking.wallet.balance-changed.v1"), "data")
box(ax, 9.6, 10.1, 7.8, 1.50,
    ("RabbitMQ (:5672)", "transaction.completed / reversed", "customer.registered"), "data")

# ---- NOTIFICATION SERVICE + DB
box(ax, 2.2, 6.6, 8.6, 2.00,
    ("Notification Service (:8085)",
     "STOMP WebSocket Broker + FCM Adapter",
     "SMS Banking Template Engine"), "proc")
box(ax, 12.2, 6.6, 5.2, 2.00,
    ("ewallet_notification_db", "PostgreSQL :5437", "notifications · devices"), "data")

arrow(ax, 4.5, 10.1, 5.5, 8.6, "Consume", color=NAVY, off=(-0.85, 0.0))
arrow(ax, 13.5, 10.1, 9.0, 8.6, "Consume", color=NAVY, off=(0.85, 0.0))
arrow(ax, 10.8, 7.6, 12.2, 7.6, "Lưu DB", color=GREEN, off=(0.0, 0.25))

# ---- 3 KÊNH PHÂN PHỐI (GIỮA DƯỚI)
box(ax, 0.5, 3.2, 5.2, 1.85,
    ("WebSocket STOMP", "/topic/notifications", "Đẩy biến động số dư tức thì"), "data")
box(ax, 6.4, 3.2, 5.2, 1.85,
    ("Firebase (FCM Push)", "Thông báo đẩy đa nền tảng", "Khi ứng dụng chạy nền"), "ext")
box(ax, 12.3, 3.2, 5.2, 1.85,
    ("SMS Banking Gateway", "Mẫu tin nhắn biến động số dư", "Kênh dự phòng ngoại tuyến"), "ext")

ortho_arrow(ax, [(4.8, 6.6), (4.8, 5.8), (3.1, 5.8), (3.1, 5.05)], "", color=GREEN)
arrow(ax, 6.5, 6.6, 9.0, 5.05, "", color=NAVY)
ortho_arrow(ax, [(8.5, 6.6), (8.5, 5.8), (14.9, 5.8), (14.9, 5.05)], "", color=GRAY, ls=(0, (4, 3)))

# ---- CLIENT NHẬN THÔNG BÁO (ĐÁY)
box(ax, 0.5, 0.4, 17.0, 1.45,
    ("Mobile App Flutter & Web Teller Portal",
     "Hiển thị HUD thông báo thời gian thực · Chuông thông báo · Tin nhắn SMS"), "proc")
arrow(ax, 3.1, 3.2, 3.1, 1.85, "STOMP Push", color=GREEN, off=(0.95, 0.0))
arrow(ax, 9.0, 3.2, 9.0, 1.85, "FCM Push", color=GRAY, ls=(0, (4, 3)), off=(0.85, 0.0))
arrow(ax, 14.9, 3.2, 14.9, 1.85, "SMS Alert", color=GRAY, ls=(0, (4, 3)), off=(0.85, 0.0))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_9_notification"))
