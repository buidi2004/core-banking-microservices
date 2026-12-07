import sys
import unittest
from pathlib import Path

import numpy as np

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.services.face_pipeline import DetectedFace, FacePipeline


def _make_face(*, nose_dx: float = 0.0, mouth_width: float = 24.0) -> DetectedFace:
    """Tao 5 diem moc SCRFD gia lap tren anh chua lat guong (inter_ocular = 60px)."""
    eye_mid_x = 200.0
    kps = np.array(
        [
            [170.0, 180.0],  # mat trai anh
            [230.0, 180.0],  # mat phai anh
            [eye_mid_x + nose_dx, 210.0],  # chom mui
            [eye_mid_x - mouth_width / 2.0, 250.0],  # khoe mieng trai
            [eye_mid_x + mouth_width / 2.0, 250.0],  # khoe mieng phai
        ],
        dtype=np.float32,
    )
    return DetectedFace(bbox=(140, 140, 260, 280), score=0.96, kps=kps)


class TestActiveLivenessDirectionalTdd(unittest.TestCase):
    def test_turn_left_accepts_positive_yaw_and_rejects_opposite_turn_right(self):
        neutral = _make_face(nose_dx=0.0, mouth_width=24.0)
        turned_left = _make_face(nose_dx=6.0, mouth_width=24.0)   # yaw_ratio = +0.10
        turned_right = _make_face(nose_dx=-6.0, mouth_width=24.0) # yaw_ratio = -0.10

        ok_left, reason_left = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["turn_left"],
            selfie_face=neutral,
            aux_faces=[turned_left],
        )
        self.assertTrue(ok_left, msg=f"Ky vong quay trai dung chieu duoc chap nhan: {reason_left}")
        self.assertIsNone(reason_left)

        ok_wrong_dir, reason_wrong = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["turn_left"],
            selfie_face=neutral,
            aux_faces=[turned_right],
        )
        self.assertFalse(ok_wrong_dir, msg="Quay nguoc chieu (sang phai khi yeu cau quay trai) phai bi tu choi")
        self.assertIsNotNone(reason_wrong)

    def test_turn_right_accepts_negative_yaw_and_rejects_opposite_turn_left(self):
        neutral = _make_face(nose_dx=0.0, mouth_width=24.0)
        turned_left = _make_face(nose_dx=6.0, mouth_width=24.0)
        turned_right = _make_face(nose_dx=-6.0, mouth_width=24.0)

        ok_right, reason_right = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["turn_right"],
            selfie_face=neutral,
            aux_faces=[turned_right],
        )
        self.assertTrue(ok_right, msg=f"Ky vong quay phai dung chieu duoc chap nhan: {reason_right}")
        self.assertIsNone(reason_right)

        ok_wrong_dir, reason_wrong = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["turn_right"],
            selfie_face=neutral,
            aux_faces=[turned_left],
        )
        self.assertFalse(ok_wrong_dir, msg="Quay nguoc chieu (sang trai khi yeu cau quay phai) phai bi tu choi")
        self.assertIsNotNone(reason_wrong)

    def test_smile_requires_mouth_expansion_above_neutral_baseline(self):
        neutral = _make_face(nose_dx=0.0, mouth_width=24.0)
        not_smiling = _make_face(nose_dx=0.0, mouth_width=24.2)
        smiling = _make_face(nose_dx=0.0, mouth_width=28.5)

        ok_fail, reason_fail = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["smile"],
            selfie_face=neutral,
            aux_faces=[not_smiling],
        )
        self.assertFalse(ok_fail)
        self.assertIsNotNone(reason_fail)

        ok_pass, reason_pass = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["smile"],
            selfie_face=neutral,
            aux_faces=[smiling],
        )
        self.assertTrue(ok_pass, msg=f"Ky vong cuoi nhe vuot nguong duoc chap nhan: {reason_pass}")
        self.assertIsNone(reason_pass)

    def test_roll_tilt_without_yaw_does_not_falsely_trigger_turn_left_or_right(self):
        neutral = _make_face(nose_dx=0.0, mouth_width=24.0)
        # Xoay toan bo 5 diem moc quanh tam mat 15 do (chi nghieng vai, khong quay dau):
        # Xoay 2D se lam mui lech theo truc X nhung theo truc noi 2 mat (roll-invariant) yaw_ratio van ~ 0.
        theta = np.deg2rad(15.0)
        rot = np.array([[np.cos(theta), -np.sin(theta)], [np.sin(theta), np.cos(theta)]], dtype=np.float32)
        center = np.array([200.0, 200.0], dtype=np.float32)
        rolled_kps = ((neutral.kps - center) @ rot.T) + center
        rolled_only = DetectedFace(bbox=neutral.bbox, score=0.96, kps=rolled_kps)

        ok_left, _ = FacePipeline.verify_active_liveness_frames(["turn_left"], neutral, [rolled_only])
        ok_right, _ = FacePipeline.verify_active_liveness_frames(["turn_right"], neutral, [rolled_only])
        self.assertFalse(ok_left, msg="Chi nghieng vai (roll) khong duoc gia danh quay trai")
        self.assertFalse(ok_right, msg="Chi nghieng vai (roll) khong duoc gia danh quay phai")

    def test_multi_challenge_combo_with_none_slots_and_static_replay_rejection(self):
        neutral = _make_face(nose_dx=0.0, mouth_width=24.0)
        blink_aux = _make_face(nose_dx=0.5, mouth_width=24.0)
        turn_left_aux = _make_face(nose_dx=7.0, mouth_width=24.0)
        turn_right_aux = _make_face(nose_dx=-7.0, mouth_width=24.0)
        smile_aux = _make_face(nose_dx=0.0, mouth_width=29.0)

        # Hop le du bo 3 thu thach + 1 slot None xen ke
        ok_combo, reason = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["blink", "turn_left", "smile"],
            selfie_face=neutral,
            aux_faces=[None, blink_aux, turn_left_aux, smile_aux],
        )
        self.assertTrue(ok_combo, msg=f"Combo 3 buoc dung huong phai pass: {reason}")

        # Tu choi neu aux_faces quay nguoc (turn_right thay vi turn_left) du van co smile
        ok_opposite, _ = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["blink", "turn_left", "smile"],
            selfie_face=neutral,
            aux_faces=[blink_aux, turn_right_aux, smile_aux],
        )
        self.assertFalse(ok_opposite)

        # Tu choi static replay (3 frame tinh y het selfie)
        ok_replay, _ = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["blink", "turn_right", "smile"],
            selfie_face=neutral,
            aux_faces=[neutral, neutral, neutral],
        )
        self.assertFalse(ok_replay)

        # Tu choi neu tat ca aux_faces deu None
        ok_none, _ = FacePipeline.verify_active_liveness_frames(
            issued_challenges=["blink"],
            selfie_face=neutral,
            aux_faces=[None, None],
        )
        self.assertFalse(ok_none)

    def test_pre_turned_or_pre_smiling_static_photo_replay_is_rejected(self):
        # Anh tinh da quay san (+0.10) va cuoi san (mouth=48/60=0.80) lap lai y het o selfie va aux -> phai tu choi!
        pre_posed = _make_face(nose_dx=6.0, mouth_width=48.0)
        ok_turn, _ = FacePipeline.verify_active_liveness_frames(["turn_left"], pre_posed, [pre_posed])
        ok_smile, _ = FacePipeline.verify_active_liveness_frames(["smile"], pre_posed, [pre_posed])
        self.assertFalse(ok_turn, msg="Static replay anh quay san khong duoc pass turn_left")
        self.assertFalse(ok_smile, msg="Static replay anh cuoi san khong duoc pass smile")


if __name__ == "__main__":
    unittest.main()
