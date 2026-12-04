# -*- coding: utf-8 -*-
"""Hình 2.1 — Pipeline nhận diện khuôn mặt eKYC 3 model ONNX trên GPU (SCRFD · MiniFASNetV2 · ArcFace)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, save, NAVY, GREEN, CRIMSON, GRAY

W, H = 18.0, 10.6
fig, ax = new_fig(W, H)

zone(ax, 0.35, 7.60, 17.3, 2.55, "1. TIỀN XỬ LÝ & CHỐNG GIẢ MẠO TRÊN THIẾT BỊ (ekyc_sdk NATIVE)", GREEN)
box(ax, 0.70, 7.95, 5.1, 1.65, ("CameraX / AVFoundation", "Tự động quét CCCD · Frame RGBA"), "proc")
box(ax, 6.45, 7.95, 5.1, 1.65, ("Anti-Injection Attestation", "Chống camera ảo / tiêm frame"), "data")
box(ax, 12.20, 7.95, 5.1, 1.65, ("Mã hóa Hybrid Session", "AES-256-GCM + RSA-OAEP-SHA256"), "proc")
arrow(ax, 5.80, 8.77, 6.45, 8.77, "", color=NAVY)
arrow(ax, 11.55, 8.77, 12.20, 8.77, "gửi gRPC", color=NAVY, off=(0.0, 0.25))

zone(ax, 0.35, 3.60, 17.3, 3.40, "2. PIPELINE 3 MODEL ONNX CUDA (ai-inference-service :50051)", NAVY)
box(ax, 0.70, 4.15, 3.8, 2.05, ("Model 1: SCRFD-10G", "det_10g.onnx (GPU)", "Phát hiện 5 điểm mốc mặt"), "proc")
box(ax, 5.10, 4.15, 3.8, 2.05, ("Model 2: MiniFASNetV2", "Anti-Spoofing PAD", "Liveness khung hình phụ"), "proc")
box(ax, 9.50, 4.15, 3.8, 2.05, ("Model 3: ArcFace r50", "w600k_r50.onnx", "Trích vector 512 chiều"), "proc")
box(ax, 13.90, 4.15, 3.4, 2.05, ("So khớp Cosine 1:1", "Selfie <-> Ảnh chip DG2", "Ngưỡng >= 0,42"), "data")

arrow(ax, 14.75, 7.95, 2.60, 6.20, "Giải mã AAD", color=NAVY, off=(0.0, 0.25))
arrow(ax, 4.50, 5.17, 5.10, 5.17, "", color=NAVY)
arrow(ax, 8.90, 5.17, 9.50, 5.17, "Live", color=GREEN, off=(0.0, 0.25))
arrow(ax, 13.30, 5.17, 13.90, 5.17, "512-d", color=NAVY, off=(0.0, 0.25))

# Tầng kết quả
box(ax, 0.70, 0.65, 5.2, 1.85, ("Từ chối (403 / 422)", "Ảnh giả / lệch mặt / không khớp"), "err")
box(ax, 6.60, 0.65, 5.2, 1.85, ("Lưu bằng chứng MinIO", "Postgres eKYC :5440 (Audit)"), "data")
box(ax, 12.40, 0.65, 5.0, 1.85, ("Xác nhận QĐ 2345", "Cập nhật KYC Level · identity :8081"), "proc")

arrow(ax, 7.00, 4.15, 3.30, 2.50, "Spoof", color=CRIMSON, ls=(0, (4, 3)), off=(-0.4, 0.0))
arrow(ax, 15.60, 4.15, 9.20, 2.50, "Match >= 0,42", color=GREEN, off=(-0.2, 0.0))
arrow(ax, 15.60, 4.15, 14.90, 2.50, "Approve", color=NAVY, off=(0.55, 0.0))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_1_ekyc_pipeline"))
