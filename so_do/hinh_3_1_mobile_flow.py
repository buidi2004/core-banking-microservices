# -*- coding: utf-8 -*-
"""Hình 3.1 — Sơ đồ luồng điều hướng màn hình Mobile PK01–PK09 theo GoRouter."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.4, 15.8
fig, ax = new_fig(W, H)

# ---- HÀNG 1: KHỞI ĐỘNG & SHELL 4 TAB ĐÁY (y = 13.3..15.3)
box(ax, 0.45, 13.55, 2.95, 1.55, ("SplashScreen", "/splash · Hoa Sen Nở"), "proc")
box(ax, 3.90, 13.55, 3.45, 1.55, ("Login / Register / OTP", "/auth/login · JWT + PIN"), "proc")
box(ax, 9.35, 13.35, 8.55, 1.95,
    ("StatefulShellRoute — 4 Tab Đáy (IOSLiquidGlassTabBar)",
     "Trang chủ (/home) · Lịch sử (/history)",
     "Khuyến mãi (/promotions) · Thêm (/more)"), "data")

arrow(ax, 3.40, 14.32, 3.90, 14.32, "", color=NAVY)
arrow(ax, 7.35, 14.32, 9.35, 14.32, "Đã xác thực", color=GREEN, off=(0.0, 0.28))

# ---- ZONE A: CHUỖI ĐỊNH DANH eKYC + NFC (y = 5.75..12.15, cách hàng 1 1.2cm)
zone(ax, 0.35, 5.75, 17.7, 6.40, "NHÓM A: LUỒNG ĐỊNH DANH eKYC & QUÉT CHIP NFC (PK01 – PK06)", GREEN)

box(ax, 0.65, 9.75, 3.45, 1.75, ("PK01: KycLevelScreen", "/profile/kyc-level", "Chọn mức định danh"), "proc")
box(ax, 5.05, 9.75, 3.80, 1.75, ("PK03: IdentityDocument", "/profile/identity-document", "CameraX/AVF Auto-scan"), "data")
box(ax, 9.80, 9.75, 3.45, 1.75, ("PK02: EKycScreen", "/profile/ekyc", "Liveness + Anti-injection"), "data")
box(ax, 14.20, 9.75, 3.55, 1.75, ("PK04: NfcReaderScreen", "/profile/nfc-reader", "JMRTD/CoreNFC · CSCA PA"), "data")

# Nhãn Nâng cấp KYC đặt trong khoảng trống y = 12.75 (trên tiêu đề Zone A)
ortho_arrow(ax, [(11.80, 13.35), (11.80, 12.75), (2.37, 12.75), (2.37, 11.50)],
            "Nâng cấp KYC", color=NAVY, label_pos=(6.80, 12.75))
arrow(ax, 4.10, 10.62, 5.05, 10.62, "Bước 1", color=GREEN, off=(0.0, 0.25))
arrow(ax, 8.85, 10.62, 9.80, 10.62, "Bước 2", color=GREEN, off=(0.0, 0.25))
arrow(ax, 13.25, 10.62, 14.20, 10.62, "Bước 3", color=GREEN, off=(0.0, 0.25))

# Hàng dưới trong Zone A (y = 6.15..7.90)
box(ax, 12.80, 6.15, 4.95, 1.75, ("PK05: DigitalSignature", "/profile/digital-signature", "Ký số hồ sơ eKYC"), "proc")
box(ax, 6.45, 6.15, 4.90, 1.75, ("PK06: UserProfileScreen", "/profile", "Dữ liệu DG1/DG2/DG13 · C06 BCA"), "data")
box(ax, 0.65, 6.15, 4.90, 1.75, ("ConfirmTransferScreen", "/transfer/confirm (GD >= 10tr)", "Bắt buộc QĐ 2345/QĐ-NHNN"), "err")

ortho_arrow(ax, [(15.97, 9.75), (15.97, 8.85), (15.27, 8.85), (15.27, 7.90)],
            "Chip hợp lệ", color=GREEN, label_pos=(16.55, 8.85))
arrow(ax, 12.80, 7.02, 11.35, 7.02, "Hoàn tất", color=GREEN, off=(0.0, 0.25))
ortho_arrow(ax, [(3.10, 7.90), (3.10, 8.85), (11.52, 8.85), (11.52, 9.75)],
            "face-verify / quét lại", color=CRIMSON, ls=(0, (4, 3)), label_pos=(7.30, 8.85))

# ---- ZONE B & C: CHATBOT AI & BẢO MẬT (y = 0.35..4.55, cách Zone A 1.2cm!)
zone(ax, 0.35, 0.35, 17.7, 4.20, "NHÓM B & C: CHATBOT AI (PK07) & BẢO MẬT / CÀI ĐẶT LIÊN QUAN (PK08 – PK09)", NAVY)

box(ax, 0.65, 0.85, 5.20, 2.15,
    ("PK07: LiveChatScreen",
     "/support/live-chat · originScreen",
     "Quick replies · reasoning_steps"), "data")
box(ax, 6.60, 0.85, 5.30, 2.15,
    ("PK08: SecuritySettingsScreen",
     "/settings/security · PIN · Biometric",
     "Khóa tài khoản · Re-scan NFC/Face"), "proc")
box(ax, 12.65, 0.85, 4.90, 2.15,
    ("PK09: EmailSettingsScreen",
     "/profile/email-settings",
     "Xác minh email nhận chứng từ"), "proc")

# Tuyến nối từ Shell / UserProfile sang PK07, PK08, PK09 (nhãn đặt trong khe y=5.15 giữa 2 Zone)
ortho_arrow(ax, [(9.90, 13.35), (9.90, 12.50), (0.16, 12.50), (0.16, 1.92), (0.65, 1.92)],
            "Hỗ trợ AI", color=GREEN, label_pos=(1.15, 5.15))
arrow(ax, 8.90, 6.15, 8.90, 3.00, "Cài đặt bảo mật", color=NAVY, off=(0.0, 0.60))
ortho_arrow(ax, [(10.15, 6.15), (10.15, 5.15), (15.10, 5.15), (15.10, 3.00)],
            "Cập nhật email", color=NAVY, label_pos=(13.20, 5.15))
ortho_arrow(ax, [(6.60, 2.50), (6.15, 2.50), (6.15, 3.70), (18.18, 3.70), (18.18, 10.62), (17.75, 10.62)],
            "Re-scan eKYC", color=GRAY, ls=(0, (4, 3)), label_pos=(12.20, 3.70))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_3_1_mobile_flow"))
