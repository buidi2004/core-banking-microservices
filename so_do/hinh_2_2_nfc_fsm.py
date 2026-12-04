# -*- coding: utf-8 -*-
"""Hình 2.2 — Máy trạng thái hữu hạn quét chip NFC (NfcScanState / NfcAuthMode / CSCA PA)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.0, 11.2
fig, ax = new_fig(W, H)

zone(ax, 0.35, 0.45, 17.3, 10.35, "MÁY TRẠNG THÁI QUÉT CHIP NFC CCCD (ekyc_sdk · JMRTD / CoreNFC)", NAVY)

box(ax, 0.80, 7.75, 3.6, 1.90, ("1. idle", "Kiểm tra phần cứng NFC", "Hiện radar đặt thẻ"), "proc")
box(ax, 5.60, 7.75, 4.8, 1.90, ("2. scanning (AuthMode)", "Thử BAC (3DES-SM)", "Fallback PACE (AES-SM / CAN)"), "data")
box(ax, 11.60, 7.75, 5.6, 1.90, ("3. reading (FastCccdSession)", "Fast SFI + Extended-length", "Đọc DG1 · DG2 · DG13 · SOD"), "data")

arrow(ax, 4.40, 8.70, 5.60, 8.70, "Chạm thẻ", color=NAVY, off=(0.0, 0.25))
arrow(ax, 10.40, 8.70, 11.60, 8.70, "SM OK", color=GREEN, off=(0.0, 0.25))

box(ax, 11.60, 4.30, 5.6, 2.00, ("4. CSCA Passive Auth", "Kiểm tra chữ ký SOD & Hash DG", "Xác thực chứng thư C06 BCA"), "proc")
box(ax, 6.20, 1.15, 5.4, 1.95, ("5. success", "Trả dữ liệu DG1/DG2/DG13", "Đối chiếu ảnh chip <-> Selfie"), "data")
box(ax, 0.80, 1.15, 4.4, 1.95, ("6. error (Retry an toàn)", "SW 69 82 / TagLost / Timeout", "Reset SM · Hướng dẫn đặt lại"), "err")

arrow(ax, 14.40, 7.75, 14.40, 6.30, "Đủ DG", color=NAVY, off=(0.55, 0.0))
ortho_arrow(ax, [(14.40, 4.30), (14.40, 2.12), (11.60, 2.12)], "PA Hợp lệ", color=GREEN, label_pos=(13.20, 2.42))

# Error branches
ortho_arrow(ax, [(8.00, 7.75), (8.00, 5.30), (3.00, 5.30), (3.00, 3.10)],
            "SW 69 82 / Sai khóa", color=CRIMSON, ls=(0, (4, 3)), label_pos=(5.50, 5.60))
ortho_arrow(ax, [(12.80, 7.75), (12.80, 4.80), (3.00, 4.80), (3.00, 3.10)],
            "Mất kết nối", color=CRIMSON, ls=(0, (4, 3)), label_pos=(8.20, 4.50))
arrow(ax, 2.20, 3.10, 2.20, 7.75, "Thử lại", color=GRAY, ls=(0, (4, 3)), off=(-0.65, 0.0))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_2_nfc_fsm"))
