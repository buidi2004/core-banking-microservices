# -*- coding: utf-8 -*-
"""Hình 2.10 — Luồng định danh eKYC end-to-end với NFC & kiến trúc tách dịch vụ."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, ortho_arrow, seg, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.0, 16.0
fig, ax = new_fig(W, H)

# ---- MOBILE APP
box(ax, 5.0, 14.1, 8.0, 1.40,
    ("Mobile App (Flutter + ekyc_sdk)",
     "PK01–PK06 · Hybrid AES/RSA · FastCccdSession"), "proc")

# ---- 4 BƯỚC THU THẬP TẠI CLIENT
steps = [
    (0.40, 3.95, ("B1: Chụp CCCD", "OCR 2 mặt · MLKit", "Dựng key BAC/CAN")),
    (4.80, 3.95, ("B2: Selfie + Liveness", "Chống giả mạo", "Thu aux frames")),
    (9.20, 3.95, ("B3: Quét chip NFC", "BAC / PACE ICAO 9303", "Đọc DG1, DG2, DG13")),
    (13.60, 4.00, ("B4: Xác thực GD lớn", "QĐ 2345/QĐ-NHNN", "So khớp ảnh chip 1:1")),
]
for sx, sw, stext in steps:
    box(ax, sx, 11.1, sw, 1.85, stext, "proc")
    arrow(ax, 9.0, 14.1, sx + sw / 2.0, 12.95, "", color=NAVY)
    seg(ax, sx + sw / 2.0, 11.1, sx + sw / 2.0, 10.55, NAVY)

# Collector bus gom cả 4 nhánh vào API Gateway -> eKYC Service
seg(ax, 2.375, 10.55, 15.60, 10.55, NAVY)
arrow(ax, 9.0, 10.55, 9.0, 9.95, "", color=NAVY)

# ---- GATEWAY & eKYC SERVICE
box(ax, 2.2, 8.45, 13.6, 1.50,
    ("API Gateway (:8080) -> eKYC Service (:8091)",
     "JWT · X-Internal-Key · Lưu ảnh tạm MinIO :9000 · Phiên Redis TTL 900s"), "proc")

# ---- AI INFERENCE SERVICE (INTERNAL)
box(ax, 2.2, 5.75, 13.6, 1.65,
    ("AI Inference Service (gRPC :50051 / HTTP :8900)",
     "Cô lập mạng ekyc-internal-net · GPU GTX 1650 · SCRFD + MiniFASNetV2 + ArcFace"), "data")
arrow(ax, 9.0, 8.45, 9.0, 7.40, "gRPC nội bộ (Presigned URL MinIO)", color=NAVY, off=(2.15, 0.0))

# ---- 3 NHÁNH KẾT QUẢ
box(ax, 0.4, 2.95, 5.2, 1.75, ("Đạt ngưỡng (>= 0,52)", "Liveness Pass · Chip hợp lệ", "Tự động duyệt eKYC"), "data")
box(ax, 6.4, 2.95, 5.2, 1.75, ("Cần duyệt tay (0,40–0,52)", "Thiếu sáng / Nghi vấn", "Chuyển hàng đợi Teller"), "ext")
box(ax, 12.4, 2.95, 5.2, 1.75, ("Thất bại (< 0,40)", "Giả mạo / Sai người", "Từ chối & yêu cầu chụp lại"), "err")

ortho_arrow(ax, [(6.0, 5.75), (6.0, 5.20), (3.0, 5.20), (3.0, 4.70)], "", color=GREEN)
arrow(ax, 9.0, 5.75, 9.0, 4.70, "", color=GRAY, ls=(0, (4, 3)))
ortho_arrow(ax, [(12.0, 5.75), (12.0, 5.20), (15.0, 5.20), (15.0, 4.70)], "", color=CRIMSON, ls=(0, (4, 3)))

# ---- IDENTITY SERVICE
box(ax, 2.2, 0.40, 13.6, 1.50,
    ("Identity Service (:8081) & Audit DB (:5440)",
     "Cập nhật KYC Level · Hash CCCD · Biometric Proof · Nhật ký kiểm toán"), "proc")
ortho_arrow(ax, [(3.0, 2.95), (3.0, 2.35), (6.2, 2.35), (6.2, 1.90)], "Cập nhật KYC", color=GREEN, label_pos=(3.0, 2.35))
arrow(ax, 9.0, 2.95, 9.0, 1.90, "Duyệt thủ công", color=GRAY, ls=(0, (4, 3)), off=(1.0, 0.0))
ortho_arrow(ax, [(15.0, 2.95), (15.0, 2.35), (11.8, 2.35), (11.8, 1.90)], "Ghi nhận từ chối", color=CRIMSON, ls=(0, (4, 3)), label_pos=(15.0, 2.35))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_3_ekyc"))
