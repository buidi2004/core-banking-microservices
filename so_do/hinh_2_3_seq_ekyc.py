# -*- coding: utf-8 -*-
"""Hình 2.3 — Sơ đồ tuần tự luồng định danh eKYC end-to-end (tách lớp ekyc-service & ai-inference-service)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, arrow, seg, save, NAVY, GREEN, CRIMSON, GRAY, INK

W, H = 18.0, 15.6
fig, ax = new_fig(W, H)

# ---- 6 PARTICIPANTS (hàng trên)
parts = [
    (0.30, 2.50, ("Mobile", "ekyc_sdk"), "proc"),
    (3.15, 2.55, ("API Gateway", ":8080"), "proc"),
    (6.05, 2.75, ("ekyc-service", ":8091 · Java"), "proc"),
    (9.15, 2.95, ("ai-inference", "gRPC :50051 GPU"), "data"),
    (12.45, 2.55, ("identity-svc", ":8081"), "proc"),
    (15.35, 2.35, ("Redis / MinIO", "db 2 · :9000"), "ext"),
]
xs = []
for px, pw, ptxt, pkind in parts:
    box(ax, px, 14.05, pw, 1.25, ptxt, pkind)
    cx = px + pw / 2.0
    xs.append(cx)
    seg(ax, cx, 14.05, cx, 0.45, GRAY, lw=1.1, ls=(0, (4, 3)), zorder=1)

x_mob, x_gw, x_ekyc, x_ai, x_id, x_st = xs

# ---- SEQUENCE MESSAGES (từ trên xuống dưới)
def msg(y, x1, x2, label, color=NAVY, ls="-"):
    arrow(ax, x1, y, x2, y, label, color=color, ls=ls, off=(0.0, 0.24), fs=7.0, zorder=4)

msg(13.20, x_mob, x_gw, "1. POST /ekyc/session", NAVY)
msg(12.50, x_gw, x_ekyc, "chuyển tiếp (+X-Internal-Key)", NAVY)
msg(11.80, x_ekyc, x_st, "2. Lưu session_id + nonce (TTL 900s)", NAVY)
msg(11.10, x_ekyc, x_mob, "3. Trả phiên + Public Key RSA-OAEP", GREEN, (0, (4, 3)))

msg(10.20, x_mob, x_gw, "4. POST /ekyc/verify (AES/RSA)", NAVY)
msg(9.50, x_gw, x_ekyc, "JWT + X-Internal-Key", NAVY)
msg(8.80, x_ekyc, x_st, "5. Tiêu nonce + Upload ảnh lên MinIO", NAVY)
msg(8.05, x_ekyc, x_ai, "6. gRPC Verify (Presigned URL)", NAVY)

# Khối xử lý GPU bên trong ai-inference-service
box(ax, x_ai - 2.35, 6.30, 4.70, 1.35,
    ("ONNX GPU (ekyc-internal-net)", "SCRFD -> Image Quality", "MiniFASNetV2 -> ArcFace"), "data", zorder=5)

msg(5.75, x_ai, x_ekyc, "7. Trả similarity + liveness_score", GREEN, (0, (4, 3)))
msg(4.95, x_ekyc, x_id, "8. POST sync auto-approve / manual-review", NAVY)
msg(4.15, x_ekyc, x_mob, "9. HTTP 200 VerifyResult (match >= ngưỡng)", GREEN, (0, (4, 3)))

# Luồng QĐ 2345 (GD >= 10 triệu)
msg(3.15, x_mob, x_gw, "10. POST /ekyc/face-verify", CRIMSON)
msg(2.45, x_gw, x_ekyc, "GD >= 10 triệu (+X-Internal-Key)", CRIMSON)
msg(1.75, x_ekyc, x_id, "11. Lấy biometric template đã ĐK", NAVY)
msg(1.20, x_ekyc, x_ai, "12. gRPC FaceMatch 1:1", CRIMSON)
msg(0.65, x_ekyc, x_mob, "13. BiometricProof -> Chốt GD / Từ chối", GREEN, (0, (4, 3)))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_3_seq_ekyc"))
