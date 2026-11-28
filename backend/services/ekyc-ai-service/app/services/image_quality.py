"""Module đánh giá chất lượng ảnh sinh trắc học khuôn mặt (Image Quality Assessment - IQA).
Xử lý các lỗi thực tế:
1. Độ nét (Laplacian Variance): Chống mờ, out-focus, ống kính dính vân tay.
2. Độ sáng trung bình (Brightness Intensity): Chống ngược sáng (quá tối) hoặc lóa đèn (cháy sáng).
3. Cân bằng sáng 2 bên mặt (Lighting Symmetry): Chống đèn tạt ngang chia đôi bóng mặt.
4. Ám màu bất thường (Color Cast): Phát hiện đèn LED màu làm sai lệch sắc tố da.
"""
from __future__ import annotations

import cv2
import numpy as np


class ImageQualityAssessment:
    MIN_LAPLACIAN_VAR = 18.0
    MIN_BRIGHTNESS = 40.0
    MAX_BRIGHTNESS = 228.0
    MAX_SYMMETRY_DIFF = 0.48
    MIN_SATURATION = 6.0
    MAX_SATURATION = 175.0
    MIN_FACE_RATIO = 0.16
    MAX_FACE_RATIO = 0.85
    MIN_FACE_WIDTH_PX = 72
    MIN_INTER_OCULAR_PX = 24.0
    MAX_ROLL_DEGREES = 20.0
    MAX_HIGHLIGHT_RATIO = 0.30
    MAX_SHADOW_RATIO = 0.42

    @staticmethod
    def _check_occlusion(
        img_bgr: np.ndarray,
        x1: int,
        y1: int,
        x2: int,
        y2: int,
        kps: np.ndarray | None,
    ) -> tuple[str | None, str | None, str | None]:
        """Phát hiện che khuất vùng mắt (kính râm) hoặc vùng mũi/miệng (khẩu trang)."""
        if kps is None or len(kps) < 5 or not bool(np.any(kps[:2] != 0)):
            return None, None, None

        h, w = img_bgr.shape[:2]
        bw = max(1, x2 - x1)
        bh = max(1, y2 - y1)
        if bw < 60 or bh < 60:
            return None, None, None

        dx = float(kps[1][0] - kps[0][0])
        dy = float(kps[1][1] - kps[0][1])
        inter_ocular = (dx * dx + dy * dy) ** 0.5
        if inter_ocular < 20.0:
            return None, None, None

        # Vùng tham chiếu da má/trán (nằm giữa 2 mắt và mũi, ít bị kính/khẩu trang che)
        cx = int(round(float(kps[2][0])))
        cy_cheek = int(round((float(kps[0][1]) + float(kps[1][1])) / 2.0 + inter_ocular * 0.35))
        cr = max(6, int(round(inter_ocular * 0.16)))
        cheek_patch = img_bgr[max(0, cy_cheek - cr): min(h, cy_cheek + cr), max(0, cx - cr): min(w, cx + cr)]
        if cheek_patch.size == 0:
            return None, None, None

        cheek_hsv = cv2.cvtColor(cheek_patch, cv2.COLOR_BGR2HSV)
        cheek_v = float(np.mean(cheek_hsv[:, :, 2]))
        cheek_h = float(np.mean(cheek_hsv[:, :, 0]))

        # 1. Kiểm tra kính râm / che vùng mắt tại 2 điểm mốc mắt
        er = max(5, int(round(inter_ocular * 0.15)))
        dark_eyes = 0
        tinted_eyes = 0
        for idx in (0, 1):
            ex, ey = int(round(float(kps[idx][0]))), int(round(float(kps[idx][1])))
            eye_patch = img_bgr[max(0, ey - er): min(h, ey + er), max(0, ex - er): min(w, ex + er)]
            if eye_patch.size == 0:
                continue
            eye_hsv = cv2.cvtColor(eye_patch, cv2.COLOR_BGR2HSV)
            eye_v = float(np.mean(eye_hsv[:, :, 2]))
            eye_s = float(np.mean(eye_hsv[:, :, 1]))
            eye_h = float(np.mean(eye_hsv[:, :, 0]))
            eye_std = float(np.std(eye_hsv[:, :, 2]))
            if (eye_v < 45.0 and cheek_v - eye_v > 45.0) or (eye_v < 65.0 and eye_std < 7.5 and cheek_v - eye_v > 35.0):
                dark_eyes += 1
            elif eye_s > 110.0 and abs(eye_h - cheek_h) > 18.0 and eye_std < 18.0:
                tinted_eyes += 1

        if dark_eyes >= 2 or tinted_eyes >= 2:
            return (
                "EKYC_OCCLUDED_EYES",
                f"Phát hiện vật che vùng mắt (dark={dark_eyes}, tinted={tinted_eyes})",
                "Phát hiện kính râm hoặc vật che vùng mắt. Vui lòng tháo kính trước khi xác thực.",
            )

        # 2. Kiểm tra khẩu trang / che vùng mũi miệng (so sánh nửa dưới mặt với nửa trên trong không gian LAB)
        nose_y = int(round(float(kps[2][1])))
        upper_y1 = max(y1, int(y1 + bh * 0.15))
        upper_y2 = min(y2, max(upper_y1 + 10, nose_y))
        lower_y1 = max(y1, nose_y)
        lower_y2 = min(y2, int(y2 - bh * 0.05))
        if upper_y2 - upper_y1 >= 12 and lower_y2 - lower_y1 >= 12:
            ux1 = max(x1, int(x1 + bw * 0.2))
            ux2 = min(x2, int(x2 - bw * 0.2))
            upper_roi = img_bgr[upper_y1:upper_y2, ux1:ux2]
            lower_roi = img_bgr[lower_y1:lower_y2, ux1:ux2]
            if upper_roi.size > 0 and lower_roi.size > 0:
                upper_lab = cv2.cvtColor(upper_roi, cv2.COLOR_BGR2LAB).astype(np.float32)
                lower_lab = cv2.cvtColor(lower_roi, cv2.COLOR_BGR2LAB).astype(np.float32)
                color_shift = abs(float(np.mean(lower_lab[:, :, 1])) - float(np.mean(upper_lab[:, :, 1]))) + abs(
                    float(np.mean(lower_lab[:, :, 2])) - float(np.mean(upper_lab[:, :, 2]))
                )
                lower_hsv = cv2.cvtColor(lower_roi, cv2.COLOR_BGR2HSV)
                lower_sat = float(np.mean(lower_hsv[:, :, 1]))
                lower_l = float(np.mean(lower_lab[:, :, 0]))
                lower_std = float(np.std(lower_lab[:, :, 0]))
                # Phân biệt râu đen (tối + có kết cấu sợi: lower_l < 80 & lower_std >= 12) với khẩu trang
                is_dark_beard = lower_l < 80.0 and lower_std >= 12.0
                is_white_or_gray_mask = lower_sat < 24.0 and lower_l > 155.0 and lower_std < 18.0
                is_black_smooth_mask = lower_sat < 22.0 and lower_l < 75.0 and lower_std < 11.0
                is_colored_mask = (
                    not is_dark_beard
                    and color_shift > 26.0
                    and lower_std < 15.0
                    and (lower_sat < 28.0 or lower_sat > 110.0 or lower_std < 12.0)
                )
                if is_white_or_gray_mask or is_black_smooth_mask or is_colored_mask:
                    return (
                        "EKYC_OCCLUDED_MASK",
                        f"Phát hiện vật che vùng mũi/miệng (color_shift={color_shift:.1f}, lower_sat={lower_sat:.1f}, lower_l={lower_l:.1f}, lower_std={lower_std:.1f})",
                        "Phát hiện khẩu trang hoặc vật che vùng mũi/miệng. Vui lòng tháo khẩu trang khi xác thực.",
                    )

        return None, None, None

    @staticmethod
    def assess_face(
        img_bgr: np.ndarray,
        bbox: tuple[int, int, int, int],
        kps: np.ndarray | None = None,
    ) -> dict:
        """Đánh giá toàn diện chất lượng vùng mặt chuẩn hóa 224x224 (nét, sáng, clipping, roll, cân bằng)."""
        x1, y1, x2, y2 = bbox
        h, w = img_bgr.shape[:2]
        x1 = max(0, min(w - 1, int(x1)))
        y1 = max(0, min(h - 1, int(y1)))
        x2 = max(x1 + 1, min(w, int(x2)))
        y2 = max(y1 + 1, min(h, int(y2)))

        # Thêm padding nhẹ 10% quanh mặt
        bw, bh = x2 - x1, y2 - y1
        px1 = max(0, int(x1 - bw * 0.1))
        py1 = max(0, int(y1 - bh * 0.1))
        px2 = min(w, int(x2 + bw * 0.1))
        py2 = min(h, int(y2 + bh * 0.1))

        face_crop = img_bgr[py1:py2, px1:px2]
        if face_crop.size == 0 or face_crop.shape[0] < 20 or face_crop.shape[1] < 20:
            msg = "Vùng mặt quá nhỏ hoặc không đạt chuẩn. Vui lòng đưa điện thoại lại gần hơn."
            return {
                "passed": False,
                "reason": msg,
                "issues": [msg],
                "error_code": "EKYC_FACE_TOO_SMALL",
                "error_message": msg,
            }

        # Chuẩn hóa vùng mặt về 224x224 trước khi đo Laplacian để ngưỡng không lệch theo độ phân giải ảnh
        norm_face = cv2.resize(face_crop, (224, 224), interpolation=cv2.INTER_AREA)
        gray = cv2.cvtColor(norm_face, cv2.COLOR_BGR2GRAY)

        # 1. Độ nét bằng phương sai toán tử Laplacian (chuẩn hóa 224x224)
        laplacian_var = float(cv2.Laplacian(gray, cv2.CV_32F).var())
        is_sharp = laplacian_var >= ImageQualityAssessment.MIN_LAPLACIAN_VAR

        # 2. Độ sáng trung bình + tỷ lệ cháy sáng (clipping highlights) / tối cục bộ (shadows)
        mean_brightness = float(np.mean(gray))
        highlight_ratio = float(np.mean(gray >= 248))
        shadow_ratio = float(np.mean(gray <= 18))
        is_brightness_ok = (
            ImageQualityAssessment.MIN_BRIGHTNESS
            <= mean_brightness
            <= ImageQualityAssessment.MAX_BRIGHTNESS
            and highlight_ratio <= ImageQualityAssessment.MAX_HIGHLIGHT_RATIO
            and shadow_ratio <= ImageQualityAssessment.MAX_SHADOW_RATIO
        )

        # 3. Cân bằng sáng 2 bên mặt (ưu tiên chia quanh tâm mũi nếu có kps hợp lệ)
        crop_raw_gray = cv2.cvtColor(face_crop, cv2.COLOR_BGR2GRAY)
        fw = crop_raw_gray.shape[1]
        mid = fw // 2
        has_valid_kps = kps is not None and len(kps) >= 2 and bool(np.any(kps[:2] != 0))
        if has_valid_kps and len(kps) >= 3 and bool(np.any(kps[2] != 0)):
            nose_x = int(round(float(kps[2][0]) - px1))
            if fw * 0.25 <= nose_x <= fw * 0.75:
                mid = nose_x
        left_half = crop_raw_gray[:, : max(1, mid)]
        right_half = crop_raw_gray[:, mid:]
        mean_left = float(np.mean(left_half))
        mean_right = float(np.mean(right_half))
        max_mean = max(mean_left, mean_right, 1.0)
        symmetry_diff = abs(mean_left - mean_right) / max_mean
        is_symmetric = symmetry_diff <= ImageQualityAssessment.MAX_SYMMETRY_DIFF

        # 4. Màu sắc tự nhiên (chặn ảnh photocopy đen trắng lẫn đèn LED ám màu gắt)
        hsv = cv2.cvtColor(norm_face, cv2.COLOR_BGR2HSV)
        sat_mean = float(np.mean(hsv[:, :, 1]))
        is_natural_color = (
            ImageQualityAssessment.MIN_SATURATION
            <= sat_mean
            <= ImageQualityAssessment.MAX_SATURATION
        )

        # 5. Kích thước mặt & khoảng cách 2 mắt
        face_ratio = bw / float(max(w, 1))
        inter_ocular = None
        roll_deg = 0.0
        if has_valid_kps:
            dx = float(kps[1][0] - kps[0][0])
            dy = float(kps[1][1] - kps[0][1])
            inter_ocular = float((dx * dx + dy * dy) ** 0.5)
            if abs(dx) >= 1e-6 or abs(dy) >= 1e-6:
                roll_deg = abs(float(np.degrees(np.arctan2(dy, dx))))

        is_min_px_ok = bw >= ImageQualityAssessment.MIN_FACE_WIDTH_PX and (
            inter_ocular is None or inter_ocular >= ImageQualityAssessment.MIN_INTER_OCULAR_PX
        )
        is_distance_ok = (
            ImageQualityAssessment.MIN_FACE_RATIO
            <= face_ratio
            <= ImageQualityAssessment.MAX_FACE_RATIO
        )
        is_roll_ok = roll_deg <= ImageQualityAssessment.MAX_ROLL_DEGREES

        # Tổng hợp toàn bộ các tiêu chí lỗi
        issues: list[str] = []
        error_code = None
        error_message = None

        def _add_issue(code: str, detail: str, user_msg: str) -> None:
            nonlocal error_code, error_message
            issues.append(detail)
            if error_code is None:
                error_code = code
                error_message = user_msg

        if not is_distance_ok:
            if face_ratio > ImageQualityAssessment.MAX_FACE_RATIO:
                _add_issue(
                    "EKYC_FACE_TOO_CLOSE",
                    f"Mặt quá gần camera (Tỷ lệ: {face_ratio:.2f} > {ImageQualityAssessment.MAX_FACE_RATIO:.2f})",
                    "Khuôn mặt quá gần camera (gây méo hình). Vui lòng đưa điện thoại ra xa một chút.",
                )
            else:
                _add_issue(
                    "EKYC_FACE_TOO_FAR",
                    f"Mặt quá xa camera (Tỷ lệ: {face_ratio:.2f} < {ImageQualityAssessment.MIN_FACE_RATIO:.2f})",
                    "Khuôn mặt quá xa camera. Vui lòng đưa điện thoại lại gần hơn.",
                )
        elif not is_min_px_ok:
            _add_issue(
                "EKYC_FACE_TOO_SMALL",
                f"Độ phân giải vùng mặt quá thấp (width={bw}px, inter_ocular={inter_ocular})",
                "Ảnh khuôn mặt quá nhỏ hoặc thiếu chi tiết. Vui lòng đưa điện thoại lại gần hơn.",
            )

        if not is_roll_ok:
            _add_issue(
                "EKYC_HEAD_TILTED",
                f"Đầu nghiêng quá mức (roll={roll_deg:.1f}° > {ImageQualityAssessment.MAX_ROLL_DEGREES:.0f}°)",
                "Đầu đang bị nghiêng sang một bên. Vui lòng giữ thẳng đầu khi chụp.",
            )

        if not is_sharp:
            _add_issue(
                "EKYC_BLURRY_IMAGE",
                f"Mờ nét (Laplacian: {laplacian_var:.1f} < {ImageQualityAssessment.MIN_LAPLACIAN_VAR:.1f})",
                "Ảnh khuôn mặt bị mờ. Vui lòng lau sạch camera trước và giữ chắc tay.",
            )

        if not is_brightness_ok:
            if mean_brightness < ImageQualityAssessment.MIN_BRIGHTNESS or shadow_ratio > ImageQualityAssessment.MAX_SHADOW_RATIO:
                _add_issue(
                    "EKYC_POOR_LIGHTING",
                    f"Quá tối / Ngược sáng (Độ sáng: {mean_brightness:.1f}, shadow: {shadow_ratio:.2f})",
                    "Khuôn mặt bị tối hoặc ngược sáng. Vui lòng bật bù sáng hoặc di chuyển ra nơi đủ sáng.",
                )
            else:
                _add_issue(
                    "EKYC_OVEREXPOSED_LIGHTING",
                    f"Cháy sáng / Lóa đèn (Độ sáng: {mean_brightness:.1f}, highlight: {highlight_ratio:.2f})",
                    "Khuôn mặt bị lóa sáng quá mạnh. Vui lòng tránh nguồn sáng chiếu trực diện.",
                )

        if not is_symmetric:
            _add_issue(
                "EKYC_UNEVEN_LIGHTING",
                f"Ánh sáng chia đôi mặt (Độ lệch: {symmetry_diff * 100:.1f}% > {ImageQualityAssessment.MAX_SYMMETRY_DIFF * 100:.0f}%)",
                "Ánh sáng không đều giữa hai bên mặt. Vui lòng nhìn thẳng vào nguồn sáng.",
            )

        if not is_natural_color:
            _add_issue(
                "EKYC_UNNATURAL_LIGHTING",
                f"Màu sắc bất thường (Saturation: {sat_mean:.1f} ngoài [{ImageQualityAssessment.MIN_SATURATION:.0f}, {ImageQualityAssessment.MAX_SATURATION:.0f}])",
                "Môi trường ánh sáng không tự nhiên hoặc ảnh thiếu màu da. Vui lòng dùng ánh sáng trắng.",
            )

        occ_code, occ_detail, occ_msg = ImageQualityAssessment._check_occlusion(
            img_bgr, x1, y1, x2, y2, kps
        )
        if occ_code is not None and occ_detail is not None and occ_msg is not None:
            _add_issue(occ_code, occ_detail, occ_msg)

        passed = len(issues) == 0

        return {
            "passed": passed,
            "sharpness": round(laplacian_var, 1),
            "brightness": round(mean_brightness, 1),
            "symmetry_diff": round(symmetry_diff, 3),
            "saturation": round(sat_mean, 1),
            "face_ratio": round(face_ratio, 3),
            "roll_deg": round(roll_deg, 1),
            "issues": issues,
            "error_code": error_code,
            "error_message": error_message,
        }

