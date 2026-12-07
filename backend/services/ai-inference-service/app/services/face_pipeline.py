"""Pipeline nhận diện khuôn mặt ONNX chạy trên GTX 1650 (CUDAExecutionProvider).

Thành phần (Giai đoạn 4 roadmap — dựng sẵn từ Giai đoạn 1 để benchmark):
  1. SCRFD-10G  (det_10g.onnx)      — phát hiện khuôn mặt + 5 điểm mốc
  2. ArcFace r50 (w600k_r50.onnx)   — trích xuất vector đặc trưng 512 chiều
  3. Cosine Similarity               — so khớp selfie ↔ ảnh chip NFC

Triển khai decode SCRFD bằng numpy thuần (không cần package insightface —
tránh cython build trên Python mới; đúng logic anchor decode chuẩn InsightFace).
"""
from __future__ import annotations

import logging
import threading
from dataclasses import dataclass

import cv2
import numpy as np
import onnxruntime as ort

from ..config import FACE_MATCH_THRESHOLD, LIVENESS_THRESHOLD, model_paths

logger = logging.getLogger("ekyc.face_pipeline")

# ---------------------------------------------------------------------------
# Kết quả
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class DetectedFace:
    bbox: tuple[int, int, int, int]  # x1, y1, x2, y2
    score: float
    kps: np.ndarray  # 5 điểm mốc (2 mắt, mũi, 2 khóe miệng)


@dataclass(frozen=True)
class FaceAnalysis:
    face: DetectedFace | None
    embedding: np.ndarray | None  # 512-d đã chuẩn hóa L2
    detect_ms: float
    embed_ms: float
    # Thông tin ngữ cảnh để API có thể từ chối ảnh có người thứ hai cạnh tranh
    # với chủ thể chính, thay vì âm thầm chọn một khuôn mặt bất kỳ.
    face_count: int = 0
    has_competing_face: bool = False


# ---------------------------------------------------------------------------
# Pipeline
# ---------------------------------------------------------------------------


class FacePipeline:
    """Singleton pipeline — model nạp 1 lần lúc start (warm) để không cold-start."""

    ARCFACE_SRC_5P = np.array(
        [
            [38.2946, 51.6963],
            [73.5318, 51.5014],
            [56.0252, 71.7366],
            [41.5493, 92.3655],
            [70.7299, 92.2041],
        ],
        dtype=np.float32,
    )

    def __init__(self, providers: list[str] | None = None) -> None:
        det_path, rec_path, liv_path = model_paths()
        if providers is None:
            from ..config import ONNX_PROVIDERS
            providers = ONNX_PROVIDERS
        self.providers = list(providers)
        self._gpu_lock = threading.Lock()

        sess_opts = ort.SessionOptions()
        sess_opts.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
        sess_opts.intra_op_num_threads = 2
        sess_opts.inter_op_num_threads = 1
        sess_opts.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
        sess_opts.enable_mem_pattern = True
        # Chỉ log ERROR/FATAL từ C++ runtime để tránh spam VerifyOutputSizes khi batch > 1 trên model ArcFace static-batch
        sess_opts.log_severity_level = 3
        # Tránh giữ thêm CPU mem arena khi đang chạy trên CUDAExecutionProvider
        sess_opts.enable_cpu_mem_arena = "CUDAExecutionProvider" not in self.providers

        # Cấu hình CUDA Provider Options tối ưu RAM cho GTX 1650 (4GB VRAM)
        from ..config import GPU_MEM_LIMIT_MB
        gpu_limit_bytes = str(max(1024, GPU_MEM_LIMIT_MB) * 1024 * 1024)
        provider_options = []
        for p in self.providers:
            if p == "CUDAExecutionProvider":
                provider_options.append({
                    "device_id": "0",
                    "arena_extend_strategy": "kSameAsRequested",
                    "gpu_mem_limit": gpu_limit_bytes,
                    "cudnn_conv_algo_search": "HEURISTIC",
                    "cudnn_conv_use_max_workspace": "0",
                    "do_copy_in_default_stream": "1",
                })
            else:
                provider_options.append({})

        logger.info("Nạp model: det=%s, rec=%s, liv=%s (providers=%s)", det_path.name, rec_path.name, liv_path.name, self.providers)
        self._det = ort.InferenceSession(str(det_path), sess_opts, providers=self.providers, provider_options=provider_options)
        self._rec = ort.InferenceSession(str(rec_path), sess_opts, providers=self.providers, provider_options=provider_options)
        self._liv = ort.InferenceSession(str(liv_path), sess_opts, providers=self.providers, provider_options=provider_options)

        self._det_in = self._det.get_inputs()[0].name
        self._rec_in = self._rec.get_inputs()[0].name
        self._rec_out = self._rec.get_outputs()[0].name
        self._liv_in = self._liv.get_inputs()[0].name
        self._liv_out = self._liv.get_outputs()[0].name

        # SCRFD-10G: strides 8/16/32
        self._strides = (8, 16, 32)
        self._num_anchors = 2
        self._fmc = len(self._strides)
        self._use_kps = True

        # Pre-compute static anchors cho kích thước chuẩn 640x640 (tiết kiệm CPU mỗi request)
        self._cached_anchors: dict[int, np.ndarray] = {
            stride: self._anchors_for(640 // stride, 640 // stride, stride)
            for stride in self._strides
        }

        self.provider_used = self._det.get_providers()[0]
        logger.info("Provider đang dùng: %s", self.provider_used)

    # ------------------------------------------------------------------
    # Tiền xử lý
    # ------------------------------------------------------------------

    @staticmethod
    def _letterbox(img: np.ndarray, target: int = 640) -> tuple[np.ndarray, float, int, int]:
        """Letterbox căn giữa + đệm xám trung tính 127 (zero-point của SCRFD).
        Tránh dính biên trên/trái làm mất ngữ cảnh trán/tai trên ảnh thẻ CCCD nhỏ.
        """
        h, w = img.shape[:2]
        scale = target / max(h, w)
        nh, nw = int(round(h * scale)), int(round(w * scale))
        interp = cv2.INTER_CUBIC if scale > 1.0 else cv2.INTER_AREA
        resized = cv2.resize(img, (nw, nh), interpolation=interp)
        canvas = np.full((target, target, 3), 127, dtype=np.uint8)
        pad_x = (target - nw) // 2
        pad_y = (target - nh) // 2
        canvas[pad_y : pad_y + nh, pad_x : pad_x + nw] = resized
        return canvas, scale, pad_x, pad_y

    @staticmethod
    def _enhance_low_contrast(img_bgr: np.ndarray) -> np.ndarray:
        """Cân bằng sáng cục bộ nhẹ kênh L (CLAHE) giúp cứu ảnh CCCD/chip tối hoặc mờ tương phản."""
        lab = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2LAB)
        l_ch, a_ch, b_ch = cv2.split(lab)
        clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(4, 4))
        l_eq = clahe.apply(l_ch)
        return cv2.cvtColor(cv2.merge((l_eq, a_ch, b_ch)), cv2.COLOR_LAB2BGR)

    # ------------------------------------------------------------------
    # SCRFD decode
    # ------------------------------------------------------------------

    def detect(self, img_bgr: np.ndarray, score_thresh: float = 0.40) -> list[DetectedFace]:
        if img_bgr is None or img_bgr.size == 0:
            return []
        faces = self._detect_internal(img_bgr, score_thresh=score_thresh)
        if not faces and score_thresh > 0.25:
            # Fallback ngưỡng thấp 0.25 để nhận diện ảnh thẻ CCCD in nhỏ hoặc tương phản thấp
            faces = self._detect_internal(img_bgr, score_thresh=0.25)
        if not faces:
            # Cứu hộ cuối cùng cho ảnh chip/ngược sáng tối: CLAHE cục bộ (chỉ chạy khi 2 lượt đầu rỗng)
            enhanced = self._enhance_low_contrast(img_bgr)
            faces = self._detect_internal(enhanced, score_thresh=min(score_thresh, 0.25))
        return faces

    def _detect_internal(self, img_bgr: np.ndarray, score_thresh: float) -> list[DetectedFace]:
        h_orig, w_orig = img_bgr.shape[:2]
        canvas, scale, pad_x, pad_y = self._letterbox(img_bgr)
        blob = cv2.dnn.blobFromImage(canvas, 1.0 / 128.0, (640, 640), (127.5, 127.5, 127.5), swapRB=True)
        with self._gpu_lock:
            outputs = self._det.run(None, {self._det_in: blob})

        # Layout output det_10g (đã probe thực tế, 9 tensor 2-D không batch dim):
        # [s8(N,1), s16(N,1), s32(N,1), b8(N,4), b16(N,4), b32(N,4), k8(N,10), k16, k32]
        fmc = self._fmc
        scores_list = outputs[0:fmc]
        boxes_list = outputs[fmc : 2 * fmc]
        kps_list = outputs[2 * fmc : 3 * fmc] if self._use_kps else [None] * fmc

        all_boxes: list[np.ndarray] = []
        all_scores: list[np.ndarray] = []
        all_kps: list[np.ndarray] = []

        for idx in range(fmc):
            stride = self._strides[idx]
            grid_dim = 640 // stride  # 80 / 40 / 20
            anchors = self._cached_anchors.get(stride) if hasattr(self, "_cached_anchors") and grid_dim == 640 // stride else self._anchors_for(grid_dim, grid_dim, stride)

            s = scores_list[idx].reshape(-1)
            mask = s > score_thresh
            if not mask.any():
                continue
            b = boxes_list[idx].reshape(-1, 4)[mask].astype(np.float32)
            a = anchors[mask]

            # distance2bbox chuẩn InsightFace: khoảng cách nhân stride
            x1 = a[:, 0:1] - b[:, 0:1] * stride
            y1 = a[:, 1:2] - b[:, 1:2] * stride
            x2 = a[:, 0:1] + b[:, 2:3] * stride
            y2 = a[:, 1:2] + b[:, 3:4] * stride
            all_boxes.append(np.concatenate([x1, y1, x2, y2], axis=1))
            all_scores.append(s[mask])

            if kps_list[idx] is not None:
                k = kps_list[idx].reshape(-1, 5, 2)[mask].astype(np.float32)
                a3 = a[:, None, :].astype(np.float32)  # (N,1,2) broadcast theo 5 điểm
                kx = a3[:, :, 0:1] + k[:, :, 0:1] * stride
                ky = a3[:, :, 1:2] + k[:, :, 1:2] * stride
                all_kps.append(np.concatenate([kx, ky], axis=2))  # (N,5,2)

        if not all_boxes:
            return []

        boxes = np.concatenate(all_boxes)
        boxes[:, 0::2] = np.clip((boxes[:, 0::2] - pad_x) / scale, 0.0, float(w_orig))
        boxes[:, 1::2] = np.clip((boxes[:, 1::2] - pad_y) / scale, 0.0, float(h_orig))
        scores = np.concatenate(all_scores)
        if all_kps:
            kps_all = np.concatenate(all_kps)
            kps_all[:, :, 0] = (kps_all[:, :, 0] - pad_x) / scale
            kps_all[:, :, 1] = (kps_all[:, :, 1] - pad_y) / scale
        else:
            kps_all = None

        keep = self._nms(boxes, scores, iou_thresh=0.4)
        result: list[DetectedFace] = []
        for i in keep:
            x1, y1, x2, y2 = [int(round(v)) for v in boxes[i]]
            if x2 <= x1 or y2 <= y1:
                continue
            kps = kps_all[i].astype(np.float32) if kps_all is not None else np.zeros((5, 2), np.float32)
            result.append(DetectedFace(bbox=(x1, y1, x2, y2), score=float(scores[i]), kps=kps))
        result.sort(key=lambda f: f.score, reverse=True)
        return result

    def _anchors_for(self, w: int, h: int, stride: int) -> np.ndarray:
        """Anchor SCRFD chuẩn InsightFace: mỗi ô lưới 2 anchor TRÙNG tâm
        (không phải lệch nửa stride), thứ tự y-ngoài x-trong."""
        grid = np.stack(np.mgrid[:h, :w][::-1], axis=-1).astype(np.float32)  # (h,w,2)=(x,y)
        centers = (grid * stride).reshape(-1, 2)
        centers = np.stack([centers] * self._num_anchors, axis=1).reshape(-1, 2)  # [c,c,c,c,...]
        return centers

    @staticmethod
    def _nms(boxes: np.ndarray, scores: np.ndarray, iou_thresh: float) -> list[int]:
        x1, y1, x2, y2 = boxes[:, 0], boxes[:, 1], boxes[:, 2], boxes[:, 3]
        areas = (x2 - x1 + 1) * (y2 - y1 + 1)
        order = scores.argsort()[::-1]
        keep: list[int] = []
        while order.size > 0:
            i = order[0]
            keep.append(int(i))
            xx1 = np.maximum(x1[i], x1[order[1:]])
            yy1 = np.maximum(y1[i], y1[order[1:]])
            xx2 = np.minimum(x2[i], x2[order[1:]])
            yy2 = np.minimum(y2[i], y2[order[1:]])
            inter = np.maximum(0.0, xx2 - xx1 + 1) * np.maximum(0.0, yy2 - yy1 + 1)
            iou = inter / (areas[i] + areas[order[1:]] - inter)
            order = order[1:][iou <= iou_thresh]
        return keep

    # ------------------------------------------------------------------
    # ArcFace embedding (5-point Umeyama alignment + Horizontal-Flip TTA)
    # ------------------------------------------------------------------

    def embed(self, img_bgr: np.ndarray, face: DetectedFace) -> np.ndarray:
        """Căn chỉnh 5 điểm mốc về template ArcFace 112x112 rồi trích vector với Horizontal-Flip TTA.
        Trộn chuẩn L2 vector gốc + lật ngang trong 1 batched forward pass trên GPU
        giúp tăng độ ổn định góc nghiêng nhẹ và bất cân xứng ánh sáng phòng.
        """
        return self.embed_many([(img_bgr, face)])[0]

    def embed_many(self, items: list[tuple[np.ndarray, DetectedFace]]) -> list[np.ndarray]:
        """Trích ArcFace cho nhiều khung trong một GPU pass.

        Mỗi khuôn mặt vẫn dùng original + horizontal-flip TTA, nhưng các cặp
        được gộp chung thành một batch. Đây là phần tốn thời gian nhất của
        luồng active-liveness; với selfie + tối đa 3 khung phụ nó tránh được
        nhiều lần launch CUDA mà không thay đổi thuật toán hay ngưỡng khớp.
        """
        if not items:
            return []
        aligned_images: list[np.ndarray] = []
        for img_bgr, face in items:
            aligned = self._align_5p(img_bgr, face.kps)
            # Cân bằng sáng nhẹ khi mặt quá tối (mean L < 85) giúp ArcFace ổn định trong phòng thiếu sáng
            if float(np.mean(aligned)) < 85.0:
                aligned = self._enhance_low_contrast(aligned)
            aligned_images.extend((aligned, cv2.flip(aligned, 1)))
        blobs = cv2.dnn.blobFromImages(
            aligned_images,
            1.0 / 127.5,
            (112, 112),
            (127.5, 127.5, 127.5),
            swapRB=True,
        )
        with self._gpu_lock:
            out = self._rec.run([self._rec_out], {self._rec_in: blobs})[0]
        if out.ndim != 2 or out.shape[0] != len(aligned_images):
            raise RuntimeError("ArcFace trả về batch embedding không hợp lệ")

        embeddings: list[np.ndarray] = []
        for i in range(0, len(aligned_images), 2):
            e0 = out[i].reshape(-1).astype(np.float32)
            e1 = out[i + 1].reshape(-1).astype(np.float32)
            e0 = e0 / max(float(np.linalg.norm(e0)), 1e-9)
            e1 = e1 / max(float(np.linalg.norm(e1)), 1e-9)
            fused = e0 + e1
            embeddings.append(fused / max(float(np.linalg.norm(fused)), 1e-9))
        return embeddings

    @staticmethod
    def compute_face_quality_weight(img_bgr: np.ndarray, face: DetectedFace) -> float:
        """Tính trọng số chất lượng [0.05..1.0] cho từng khung burst để gộp embedding có trọng số."""
        if img_bgr is None or img_bgr.size == 0:
            return 0.05
        h, w = img_bgr.shape[:2]
        x1, y1, x2, y2 = face.bbox
        x1 = max(0, min(w - 1, int(x1)))
        y1 = max(0, min(h - 1, int(y1)))
        x2 = max(x1 + 1, min(w, int(x2)))
        y2 = max(y1 + 1, min(h, int(y2)))
        crop = img_bgr[y1:y2, x1:x2]
        if crop.size == 0:
            return 0.05
        norm_crop = cv2.resize(crop, (112, 112), interpolation=cv2.INTER_AREA)
        gray = cv2.cvtColor(norm_crop, cv2.COLOR_BGR2GRAY)
        lap_var = float(cv2.Laplacian(gray, cv2.CV_32F).var())
        sharp_norm = min(1.0, max(0.0, lap_var / 60.0))

        mean_b = float(np.mean(gray))
        bright_norm = max(0.0, 1.0 - abs(mean_b - 134.0) / 100.0)

        left_m = float(np.mean(gray[:, :56]))
        right_m = float(np.mean(gray[:, 56:]))
        sym_diff = abs(left_m - right_m) / max(left_m, right_m, 1.0)
        sym_norm = max(0.0, 1.0 - sym_diff / 0.48)

        yaw_norm = 1.0
        if face.kps is not None and len(face.kps) >= 3:
            inter_ocular = float(np.linalg.norm(face.kps[1] - face.kps[0]))
            eye_mid_x = (float(face.kps[0][0]) + float(face.kps[1][0])) / 2.0
            yaw_ratio = abs(float(face.kps[2][0]) - eye_mid_x) / max(inter_ocular, 1.0)
            yaw_norm = max(0.0, 1.0 - yaw_ratio / 0.25)

        det_score = float(min(1.0, max(0.0, face.score)))
        weight = 0.45 * sharp_norm + 0.20 * bright_norm + 0.15 * sym_norm + 0.10 * yaw_norm + 0.10 * det_score
        return float(min(1.0, max(0.05, weight)))

    def embed_weighted_burst(self, items: list[tuple[np.ndarray, DetectedFace]]) -> np.ndarray:
        """Gộp nhiều khung burst trong 1 GPU pass theo trọng số chất lượng từng khung."""
        if not items:
            raise ValueError("Danh sách burst rỗng")
        embs = self.embed_many(items)
        weights = [self.compute_face_quality_weight(img, face) for img, face in items]
        acc = np.zeros_like(embs[0], dtype=np.float32)
        for w_i, emb in zip(weights, embs):
            acc += float(w_i) * emb
        return acc / max(float(np.linalg.norm(acc)), 1e-9)

    def _fuse_burst_with_selfie(
        self,
        selfie_img: np.ndarray,
        selfie_analysis: FaceAnalysis,
        burst_frames: list[np.ndarray] | None,
        burst_analyses: list[FaceAnalysis] | None,
    ) -> tuple[np.ndarray | None, bool, str]:
        if selfie_analysis.embedding is None or selfie_analysis.face is None:
            return None, True, ""
        if not burst_analyses:
            return selfie_analysis.embedding, True, ""

        weights = [self.compute_face_quality_weight(selfie_img, selfie_analysis.face)]
        embs = [selfie_analysis.embedding]
        for idx, ba in enumerate(burst_analyses):
            if ba.embedding is None or ba.face is None:
                continue
            sim_selfie = self.cosine_similarity(selfie_analysis.embedding, ba.embedding)
            if sim_selfie < 0.65:
                return None, False, "Phát hiện khung hình burst không khớp chủ thể — nghi ngờ đánh tráo người"
            b_img = burst_frames[idx] if burst_frames and idx < len(burst_frames) else None
            w_i = self.compute_face_quality_weight(b_img, ba.face) if b_img is not None else 0.7
            weights.append(w_i)
            embs.append(ba.embedding)

        acc = np.zeros_like(embs[0], dtype=np.float32)
        for w_i, emb in zip(weights, embs):
            acc += float(w_i) * emb
        return acc / max(float(np.linalg.norm(acc)), 1e-9), True, ""

    @staticmethod
    def _umeyama(src: np.ndarray, dst: np.ndarray) -> np.ndarray | None:
        """Thuật toán Umeyama tính ma trận tương đồng 2D chuẩn InsightFace từ 5 điểm mốc."""
        num, dim = src.shape
        src_mean = src.mean(axis=0)
        dst_mean = dst.mean(axis=0)
        src_demean = src - src_mean
        dst_demean = dst - dst_mean
        A = np.dot(dst_demean.T, src_demean) / num
        d = np.ones((dim,), dtype=np.double)
        if np.linalg.det(A) < 0:
            d[dim - 1] = -1
        T = np.eye(dim + 1, dtype=np.double)
        U, S, V = np.linalg.svd(A)
        rank = np.linalg.matrix_rank(A)
        if rank == 0:
            return None
        elif rank == dim - 1:
            if np.linalg.det(U) * np.linalg.det(V) > 0:
                T[:dim, :dim] = np.dot(U, V)
            else:
                s = d[dim - 1]
                d[dim - 1] = -1
                T[:dim, :dim] = np.dot(U, np.dot(np.diag(d), V))
                d[dim - 1] = s
        else:
            T[:dim, :dim] = np.dot(U, np.dot(np.diag(d), V))
        scale = 1.0 / (src_demean.var(axis=0).sum() + 1e-9) * np.dot(S, d)
        T[:dim, dim] = dst_mean - scale * np.dot(T[:dim, :dim], src_mean.T)
        T[:dim, :dim] *= scale
        return T[:2, :]

    @staticmethod
    def _align_5p(img: np.ndarray, kps: np.ndarray, size: int = 112) -> np.ndarray:
        """Similarity transform đưa 5 điểm mốc về template chuẩn ArcFace 112x112."""
        src_tmpl = FacePipeline.ARCFACE_SRC_5P
        dst_kps = kps[:, :2].astype(np.float32)
        m = FacePipeline._umeyama(dst_kps, src_tmpl)
        if m is None:
            # Fallback sang LMEDS để không bị RANSAC loại bỏ nhầm inliers
            m, _ = cv2.estimateAffinePartial2D(dst_kps, src_tmpl, method=cv2.LMEDS)
        if m is None:
            # Fallback: crop thường nếu ước lượng ma trận lỗi
            x1, y1 = int(kps[:, 0].min()), int(kps[:, 1].min())
            x2, y2 = int(kps[:, 0].max()), int(kps[:, 1].max())
            pad = max(x2 - x1, y2 - y1) // 2
            crop = img[max(0, y1 - pad): y2 + pad, max(0, x1 - pad): x2 + pad]
            return cv2.resize(crop, (size, size), interpolation=cv2.INTER_CUBIC)
        return cv2.warpAffine(
            img,
            m,
            (size, size),
            flags=cv2.INTER_CUBIC,
            borderMode=cv2.BORDER_REPLICATE,
        )

    # ------------------------------------------------------------------
    # Passive Anti-Spoofing (MiniFASNetV2)
    # ------------------------------------------------------------------

    @staticmethod
    def _extract_liveness_crop(img_bgr: np.ndarray, face: DetectedFace) -> np.ndarray | None:
        """Trích xuất vùng vuông 2.7x căn ĐÚNG TÂM mặt (đệm viền đối xứng khi sát mép ảnh)
        để tránh méo tỷ lệ hoặc lệch tâm làm MiniFASNetV2 đoán nhầm replay attack.
        """
        h, w = img_bgr.shape[:2]
        x1, y1, x2, y2 = face.bbox
        bw, bh = max(1.0, float(x2 - x1)), max(1.0, float(y2 - y1))
        cx, cy = (x1 + x2) / 2.0, (y1 + y2) / 2.0
        half = max(bw, bh) * 2.7 / 2.0

        rx1, ry1 = int(round(cx - half)), int(round(cy - half))
        rx2, ry2 = int(round(cx + half)), int(round(cy + half))
        sx1, sy1 = max(0, rx1), max(0, ry1)
        sx2, sy2 = min(w, rx2), min(h, ry2)
        if sx2 <= sx1 or sy2 <= sy1:
            return None

        patch = img_bgr[sy1:sy2, sx1:sx2]
        pad_top = sy1 - ry1
        pad_bottom = ry2 - sy2
        pad_left = sx1 - rx1
        pad_right = rx2 - sx2
        if pad_top > 0 or pad_bottom > 0 or pad_left > 0 or pad_right > 0:
            patch = cv2.copyMakeBorder(
                patch,
                max(0, pad_top),
                max(0, pad_bottom),
                max(0, pad_left),
                max(0, pad_right),
                cv2.BORDER_REPLICATE,
            )
        interp = cv2.INTER_AREA if min(patch.shape[:2]) >= 80 else cv2.INTER_LINEAR
        return cv2.resize(patch, (80, 80), interpolation=interp)

    def detect_liveness(self, img_bgr: np.ndarray, face: DetectedFace) -> dict:
        """Kiểm tra passive anti-spoofing bằng MiniFASNetV2 với tỷ lệ crop vuông đối xứng 2.7x.
        Phân loại 3 lớp: 0 = print-attack, 1 = live/real, 2 = replay-attack.
        """
        import time
        t0 = time.perf_counter()
        crop_80 = self._extract_liveness_crop(img_bgr, face)
        if crop_80 is None:
            return {
                "is_live": False,
                "score": 0.0,
                "threshold": LIVENESS_THRESHOLD,
                "reason": "Vùng crop khuôn mặt không hợp lệ",
                "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            }
        # MiniFASNetV2 ONNX nhận ma trận điểm ảnh BGR chuẩn miền [0, 255] dạng float32
        blob = crop_80.astype(np.float32).transpose(2, 0, 1)[None, ...]
        with self._gpu_lock:
            outputs = self._liv.run([self._liv_out], {self._liv_in: blob})[0][0]
        exp = np.exp(outputs - np.max(outputs))
        probs = exp / np.sum(exp)
        live_score = float(probs[1])
        pred_label = int(np.argmax(probs))
        is_live = bool(pred_label == 1 and live_score >= LIVENESS_THRESHOLD)
        latency = round((time.perf_counter() - t0) * 1000, 2)
        return {
            "is_live": is_live,
            "score": round(live_score, 4),
            "threshold": LIVENESS_THRESHOLD,
            "predicted_class": pred_label,
            "class_probs": {
                "print_attack": round(float(probs[0]), 4),
                "live": round(float(probs[1]), 4),
                "replay_attack": round(float(probs[2]), 4),
            },
            "latency_ms": latency,
        }

    def detect_liveness_multi(self, frames: list[tuple[np.ndarray, DetectedFace]]) -> dict:
        """Đánh giá anti-spoofing batched nhiều khung hình (selfie + aux_frames) trong 1 GPU pass."""
        import time
        if not frames:
            return {
                "is_live": False,
                "score": 0.0,
                "threshold": LIVENESS_THRESHOLD,
                "reason": "Thiếu khung hình kiểm tra thực thể sống",
                "latency_ms": 0.0,
            }
        if len(frames) == 1:
            return self.detect_liveness(frames[0][0], frames[0][1])

        t0 = time.perf_counter()
        blobs: list[np.ndarray] = []
        for img_bgr, face in frames[:3]:
            crop_80 = self._extract_liveness_crop(img_bgr, face)
            if crop_80 is not None:
                blobs.append(crop_80.astype(np.float32).transpose(2, 0, 1))
        if not blobs:
            return self.detect_liveness(frames[0][0], frames[0][1])

        batch = np.stack(blobs, axis=0)
        with self._gpu_lock:
            logits = self._liv.run([self._liv_out], {self._liv_in: batch})[0]

        logits = logits - np.max(logits, axis=1, keepdims=True)
        exp = np.exp(logits)
        probs = exp / np.sum(exp, axis=1, keepdims=True)

        primary_probs = probs[0]
        live_scores = probs[:, 1]
        primary_live = float(live_scores[0])
        median_live = float(np.median(live_scores))
        min_live = float(np.min(live_scores))
        agg_score = max(primary_live * 0.92, 0.70 * primary_live + 0.30 * median_live)

        # Chặn tấn công ghép khung (frame-splicing) nếu khung rơi xuống ngưỡng giả mạo cực thấp
        # nhưng không phạt nhầm khung phụ bị nhòe chuyển động khi quay đầu nhanh
        any_strong_spoof = min_live <= 0.12 and primary_live < 0.75
        pred_label = int(np.argmax(primary_probs))
        is_live = bool(pred_label == 1 and not any_strong_spoof and agg_score >= LIVENESS_THRESHOLD)
        latency = round((time.perf_counter() - t0) * 1000, 2)
        return {
            "is_live": is_live,
            "score": round(agg_score, 4),
            "threshold": LIVENESS_THRESHOLD,
            "predicted_class": pred_label,
            "frame_scores": [round(float(s), 4) for s in live_scores.tolist()],
            "class_probs": {
                "print_attack": round(float(primary_probs[0]), 4),
                "live": round(float(primary_probs[1]), 4),
                "replay_attack": round(float(primary_probs[2]), 4),
            },
            "latency_ms": latency,
        }

    @staticmethod
    def _sample_skin_bgr(img_bgr: np.ndarray, face: DetectedFace) -> tuple[float, float, float] | None:
        if img_bgr is None or img_bgr.size == 0:
            return None
        h, w = img_bgr.shape[:2]
        x1, y1, x2, y2 = face.bbox
        bw = max(1, x2 - x1)
        bh = max(1, y2 - y1)
        sx1 = max(0, int(x1 + bw * 0.22))
        sx2 = min(w, int(x2 - bw * 0.22))
        sy1 = max(0, int(y1 + bh * 0.25))
        sy2 = min(h, int(y2 - bh * 0.20))
        if sx2 <= sx1 or sy2 <= sy1:
            return None
        roi = img_bgr[sy1:sy2, sx1:sx2]
        mean_bgr = np.mean(roi.reshape(-1, 3), axis=0)
        return float(mean_bgr[0]), float(mean_bgr[1]), float(mean_bgr[2])

    @staticmethod
    def verify_flash_challenge(
        baseline_frame: tuple[np.ndarray, DetectedFace],
        flash_frames: list[tuple[str, np.ndarray, DetectedFace]],
        min_channel_delta: float = 8.0,
    ) -> dict:
        """Kiểm tra PAD L3 Flash-challenge: đo độ dịch chuyển phản xạ màu R/G/B trên da mặt theo chuỗi nonce."""
        base_img, base_face = baseline_frame
        base_bgr = FacePipeline._sample_skin_bgr(base_img, base_face)
        if base_bgr is None or not flash_frames:
            return {
                "passed": False,
                "matched_steps": 0,
                "error_code": "EKYC_FLASH_CHALLENGE_FAILED",
                "reason": "Thiếu khung hình hoặc không đo được vùng da mặt cho flash-challenge",
            }
        base_b, base_g, base_r = base_bgr
        matched_steps = 0
        deltas: list[dict] = []

        for color_name, img, face in flash_frames:
            cur_bgr = FacePipeline._sample_skin_bgr(img, face)
            if cur_bgr is None:
                continue
            cb, cg, cr = cur_bgr
            cname = color_name.strip().upper()
            if cname == "RED":
                base_dom = base_r - 0.5 * (base_g + base_b)
                cur_dom = cr - 0.5 * (cg + cb)
            elif cname == "GREEN":
                base_dom = base_g - 0.5 * (base_r + base_b)
                cur_dom = cg - 0.5 * (cr + cb)
            elif cname == "BLUE":
                base_dom = base_b - 0.5 * (base_r + base_g)
                cur_dom = cb - 0.5 * (cr + cg)
            else:
                continue
            delta = cur_dom - base_dom
            ok = delta >= min_channel_delta
            if ok:
                matched_steps += 1
            deltas.append({"color": cname, "delta": round(delta, 2), "matched": ok})

        required = len(flash_frames)
        if matched_steps < required:
            return {
                "passed": False,
                "matched_steps": matched_steps,
                "required_steps": required,
                "error_code": "EKYC_FLASH_CHALLENGE_FAILED",
                "reason": "Không phát hiện phản xạ ánh sáng màn hình khớp chuỗi flash-challenge trên da mặt",
                "deltas": deltas,
            }
        return {
            "passed": True,
            "matched_steps": matched_steps,
            "required_steps": required,
            "deltas": deltas,
        }

    @staticmethod
    def assess_deepfake_temporal(
        face_crops: list[np.ndarray],
        min_mad: float = 0.45,
        max_mad: float = 45.0,
    ) -> dict:
        """Kiểm tra PAD L3 temporal consistency trên chuỗi crop mặt chống đóng băng hoặc ghép face-swap."""
        if len(face_crops) < 2:
            return {"passed": True, "min_mad": None, "max_mad": None}
        grays = []
        for crop in face_crops:
            if crop is None or crop.size == 0:
                continue
            resized = cv2.resize(crop, (112, 112), interpolation=cv2.INTER_AREA)
            gray = cv2.cvtColor(resized, cv2.COLOR_BGR2GRAY) if resized.ndim == 3 else resized
            grays.append(gray.astype(np.float32))
        if len(grays) < 2:
            return {"passed": True, "min_mad": None, "max_mad": None}

        mads = [float(np.mean(np.abs(grays[i] - grays[i - 1]))) for i in range(1, len(grays))]
        lo = min(mads)
        hi = max(mads)
        if lo < min_mad:
            return {
                "passed": False,
                "min_mad": round(lo, 3),
                "max_mad": round(hi, 3),
                "error_code": "EKYC_DEEPFAKE_SUSPECTED",
                "reason": "Chuỗi khung hình khuôn mặt đóng băng bất thường (nghi vấn luồng tổng hợp/replay)",
            }
        if hi > max_mad:
            return {
                "passed": False,
                "min_mad": round(lo, 3),
                "max_mad": round(hi, 3),
                "error_code": "EKYC_DEEPFAKE_SUSPECTED",
                "reason": "Biến thiên nhiễu ghép giữa các khung hình vượt ngưỡng tự nhiên",
            }
        return {"passed": True, "min_mad": round(lo, 3), "max_mad": round(hi, 3)}

    # ------------------------------------------------------------------
    # PAD Level 2: Temporal Motion, Moiré Replay & Server Active Liveness
    # ------------------------------------------------------------------

    @staticmethod
    def _fft_moire_peak_ratio(face_112_bgr: np.ndarray) -> tuple[float, float]:
        """Đo năng lượng đỉnh tuần hoàn tần số cao (đặc trưng lưới pixel màn hình replay)."""
        gray = cv2.cvtColor(face_112_bgr, cv2.COLOR_BGR2GRAY).astype(np.float32)
        fshift = np.fft.fftshift(np.fft.fft2(gray))
        mag = np.log1p(np.abs(fshift))
        h, w = mag.shape
        cy, cx = h // 2, w // 2
        yy, xx = np.ogrid[:h, :w]
        dist = np.sqrt((yy - cy) ** 2 + (xx - cx) ** 2)
        band = mag[(dist >= 14.0) & (dist <= 48.0)]
        if band.size == 0:
            return 0.0, 0.0
        mean_val = float(np.mean(band))
        std_val = float(np.std(band))
        max_val = float(np.max(band))
        if max_val <= 1e-6:
            return 0.0, 0.0
        peak_ratio = float((max_val - mean_val) / max_val)
        z_score = float((max_val - mean_val) / max(std_val, 1e-6))
        return peak_ratio, z_score

    def assess_pad_level2(self, frames: list[tuple[np.ndarray, DetectedFace]]) -> dict:
        """Kiểm tra PAD Level 2 bổ sung:
        1. Chống ảnh tĩnh / lặp khung hình / giả lập camera (Temporal MAD trên face-crop 112x112).
        2. Phát hiện nhiễu moiré lưới màn hình replay (2D FFT).
        """
        if not frames:
            return {"passed": True, "checks": {}}

        aligned_grays: list[np.ndarray] = []
        moire_metrics: list[tuple[float, float]] = []
        for idx, (img_bgr, face) in enumerate(frames[:4]):
            crop_112 = self._align_5p(img_bgr, face.kps)
            aligned_grays.append(cv2.cvtColor(crop_112, cv2.COLOR_BGR2GRAY).astype(np.float32))
            # Chỉ đo FFT Moiré trên khung chính (idx == 0) từ takePicture() để tránh
            # nhiễu răng cưa (aliasing) do subsampling trên các khung phụ auxFrames.
            if idx == 0:
                moire_metrics.append(self._fft_moire_peak_ratio(crop_112))

        min_mad: float | None = None
        min_hist_corr: float | None = None
        if len(aligned_grays) >= 2:
            mads = [
                float(np.mean(np.abs(aligned_grays[0] - aligned_grays[i])))
                for i in range(1, len(aligned_grays))
            ]
            min_mad = min(mads)
            max_mad = max(mads)
            # Nếu toàn bộ chuỗi khung hình đứng yên bất thường (max_mad < 1.2) -> ảnh tĩnh / lặp frame
            if max_mad < 1.2:
                max_moire = max((r for r, _ in moire_metrics), default=0.0)
                return {
                    "passed": False,
                    "error_code": "EKYC_STATIC_SPOOF",
                    "error_message": "Phát hiện khung hình tĩnh hoặc trùng lặp bất thường (nghi ngờ ảnh tĩnh hoặc giả lập camera).",
                    "checks": {"min_frame_mad": round(min_mad, 3), "max_moire_ratio": round(max_moire, 3)},
                }

            def _norm_gray_uint8(g: np.ndarray) -> np.ndarray:
                g_min, g_max = float(np.min(g)), float(np.max(g))
                if g_max - g_min < 1e-3:
                    return g.astype(np.uint8)
                scaled = (g - g_min) * (255.0 / (g_max - g_min))
                return np.clip(scaled, 0, 255).astype(np.uint8)

            base_hist = cv2.calcHist([_norm_gray_uint8(aligned_grays[0])], [0], None, [16], [0, 256])
            cv2.normalize(base_hist, base_hist)
            corrs: list[float] = []
            for g in aligned_grays[1:]:
                h_i = cv2.calcHist([_norm_gray_uint8(g)], [0], None, [16], [0, 256])
                cv2.normalize(h_i, h_i)
                corrs.append(float(cv2.compareHist(base_hist, h_i, cv2.HISTCMP_CORREL)))
            min_hist_corr = min(corrs)
            if min_hist_corr < -0.35:
                return {
                    "passed": False,
                    "error_code": "EKYC_TEMPORAL_SPLICE_DETECTED",
                    "error_message": "Phát hiện gián đoạn bất thường giữa các khung hình xác thực (nghi ngờ ghép video/virtual camera).",
                    "checks": {
                        "min_frame_mad": round(min_mad, 3),
                        "min_hist_corr": round(min_hist_corr, 3),
                    },
                }

        max_moire, max_z = max(moire_metrics, key=lambda t: t[0]) if moire_metrics else (0.0, 0.0)
        if max_moire > 0.72 and max_z > 8.5:
            return {
                "passed": False,
                "error_code": "EKYC_REPLAY_MOIRE_DETECTED",
                "error_message": "Phát hiện vân lưới màn hình thiết bị phát lại (replay attack).",
                "checks": {
                    "min_frame_mad": round(min_mad, 3) if min_mad is not None else None,
                    "min_hist_corr": round(min_hist_corr, 3) if min_hist_corr is not None else None,
                    "max_moire_ratio": round(max_moire, 3),
                    "max_moire_z": round(max_z, 2),
                },
            }

        return {
            "passed": True,
            "checks": {
                "min_frame_mad": round(min_mad, 3) if min_mad is not None else None,
                "min_hist_corr": round(min_hist_corr, 3) if min_hist_corr is not None else None,
                "max_moire_ratio": round(max_moire, 3),
                "max_moire_z": round(max_z, 2),
            },
        }

    @staticmethod
    def verify_active_liveness_frames(
        issued_challenges: list[str],
        selfie_face: DetectedFace | None,
        aux_faces: list[DetectedFace | None],
    ) -> tuple[bool, str | None]:
        """Xác minh thực chứng cử động khuôn mặt phía server từ 5 điểm mốc SCRFD trên selfie + auxFrames."""
        if not issued_challenges or selfie_face is None or not aux_faces:
            return True, None

        valid_aux = [f for f in aux_faces if f is not None and len(f.kps) >= 5]
        if not valid_aux:
            return False, "Không phát hiện khuôn mặt rõ nét trong các khung hình thử thách."

        def _metrics(face: DetectedFace) -> tuple[float, float]:
            kps = face.kps
            eye_vec = kps[1] - kps[0]
            inter_ocular = float(np.linalg.norm(eye_vec))
            eye_mid = (kps[0] + kps[1]) / 2.0
            if float(kps[1][0]) > float(kps[0][0]) and inter_ocular > 1.0:
                ex = eye_vec / inter_ocular
                yaw_ratio = float(np.dot(kps[2] - eye_mid, ex)) / inter_ocular
            else:
                yaw_ratio = (float(kps[2][0]) - float(eye_mid[0])) / max(inter_ocular, 1.0)
            mouth_ratio = float(np.linalg.norm(kps[4] - kps[3])) / max(inter_ocular, 1.0)
            return yaw_ratio, mouth_ratio

        base_yaw, base_mouth = _metrics(selfie_face)
        aux_metrics = [_metrics(f) for f in valid_aux]
        all_mouths = [base_mouth, *(m for _, m in aux_metrics)]
        min_mouth = min(all_mouths)

        for ch in issued_challenges:
            name = ch.strip().lower()
            if name in ("turn_left", "turnleft"):
                # Tren frame camera truoc chua lat guong (Android ImageAnalysis / SCRFD),
                # quay dau sang trai (vat ly) lam mui dich ve +X -> yaw_ratio tang so voi selfie trung tinh.
                # Bat buoc co bien thien thuc su so voi selfie (chong static-replay anh da quay san).
                has_turn_left = any((y - base_yaw) >= 0.045 for y, _ in aux_metrics)
                if not has_turn_left:
                    return False, "Không ghi nhận chuyển động quay đầu sang trái hợp lệ trên khung hình xác thực."
            elif name in ("turn_right", "turnright"):
                # Quay dau sang phai (vat ly) lam mui dich ve -X -> yaw_ratio giam so voi selfie trung tinh.
                has_turn_right = any((y - base_yaw) <= -0.045 for y, _ in aux_metrics)
                if not has_turn_right:
                    return False, "Không ghi nhận chuyển động quay đầu sang phải hợp lệ trên khung hình xác thực."
            elif name == "smile":
                has_smile = any(
                    (m - base_mouth) >= 0.020 or (m - min_mouth) >= 0.020
                    for _, m in aux_metrics
                )
                if not has_smile:
                    return False, "Không ghi nhận biểu cảm mỉm cười hợp lệ trên khung hình xác thực."

        return True, None

    # ------------------------------------------------------------------
    # API cấp cao
    # ------------------------------------------------------------------

    @staticmethod
    def select_primary_face(faces: list[DetectedFace], img_shape: tuple) -> DetectedFace | None:
        """Chọn khuôn mặt CHÍNH: ưu tiên khung mặt LỚN NHẤT gần tâm ảnh nhất.

        Nếu chỉ có đúng 1 khuôn mặt (như ảnh thẻ CCCD hoặc ảnh selfie thông thường),
        chọn trực tiếp khuôn mặt đó mà không khấu trừ khoảng cách tâm.
        """
        if not faces:
            return None
        if len(faces) == 1:
            return faces[0]

        h, w = img_shape[:2]
        cx, cy = w / 2.0, h * 0.42  # tâm ảnh lệch lên trên (khung chụp eKYC)
        best, best_rank = None, -1.0
        for f in faces:
            x1, y1, x2, y2 = f.bbox
            area = max(1, (x2 - x1) * (y2 - y1))
            fcx, fcy = (x1 + x2) / 2.0, (y1 + y2) / 2.0
            dist = ((fcx - cx) ** 2 + (fcy - cy) ** 2) ** 0.5
            norm_dist = min(dist / (max(w, h) / 2.0), 1.0)
            rank = area * (1.0 - 0.5 * norm_dist)
            if rank > best_rank:
                best, best_rank = f, rank
        return best

    @staticmethod
    def has_competing_face(faces: list[DetectedFace], primary: DetectedFace | None) -> bool:
        """Có khuôn mặt thứ hai đủ lớn để gây mơ hồ chủ thể hay không.

        NMS đã loại các box trùng nhau. Chỉ đánh dấu khuôn mặt khác có độ tin
        cậy tốt và diện tích >= 25% chủ thể chính, tránh từ chối ảnh chỉ vì một
        khuôn mặt rất nhỏ ở nền nhưng không chấp nhận cảnh có thể đổi người.
        """
        if primary is None:
            return False
        px1, py1, px2, py2 = primary.bbox
        primary_area = max(1, (px2 - px1) * (py2 - py1))
        for face in faces:
            if face is primary:
                continue
            x1, y1, x2, y2 = face.bbox
            area = max(1, (x2 - x1) * (y2 - y1))
            if face.score >= 0.50 and area >= primary_area * 0.25:
                return True
        return False

    def analyze(self, img_bgr: np.ndarray) -> FaceAnalysis:
        import time

        t0 = time.perf_counter()
        faces = self.detect(img_bgr)
        t1 = time.perf_counter()
        primary = self.select_primary_face(faces, img_bgr.shape)
        if primary is None:
            return FaceAnalysis(
                face=None,
                embedding=None,
                detect_ms=(t1 - t0) * 1000,
                embed_ms=0.0,
                face_count=0,
            )
        emb = self.embed(img_bgr, primary)
        t2 = time.perf_counter()
        return FaceAnalysis(
            face=primary,
            embedding=emb,
            detect_ms=(t1 - t0) * 1000,
            embed_ms=(t2 - t1) * 1000,
            face_count=len(faces),
            has_competing_face=self.has_competing_face(faces, primary),
        )

    def analyze_many(self, images: list[np.ndarray]) -> list[FaceAnalysis]:
        """Phân tích nhiều khung, gộp phần ArcFace thành một forward pass.

        SCRFD vẫn chạy từng ảnh vì detector dùng input 640x640 cố định và có
        fallback riêng cho ảnh tối. Sau đó tất cả khuôn mặt chính hợp lệ được
        đưa vào ``embed_many`` để giảm độ trễ GPU của active liveness.
        """
        import time

        detected: list[tuple[list[DetectedFace], float]] = []
        primaries: list[DetectedFace | None] = []
        for image in images:
            t0 = time.perf_counter()
            faces = self.detect(image)
            detect_ms = (time.perf_counter() - t0) * 1000
            detected.append((faces, detect_ms))
            primaries.append(self.select_primary_face(faces, image.shape))

        valid_indexes = [i for i, face in enumerate(primaries) if face is not None]
        embed_by_index: dict[int, np.ndarray] = {}
        embed_ms = 0.0
        if valid_indexes:
            t0 = time.perf_counter()
            batched = self.embed_many([(images[i], primaries[i]) for i in valid_indexes])  # type: ignore[list-item]
            # Chi phí batch là chi phí dùng chung; phân bổ để telemetry từng ảnh
            # không phóng đại tổng latency khi ghép nhiều khung.
            embed_ms = ((time.perf_counter() - t0) * 1000) / len(valid_indexes)
            embed_by_index = dict(zip(valid_indexes, batched))

        analyses: list[FaceAnalysis] = []
        for i, ((faces, detect_ms), primary) in enumerate(zip(detected, primaries)):
            analyses.append(
                FaceAnalysis(
                    face=primary,
                    embedding=embed_by_index.get(i),
                    detect_ms=detect_ms,
                    embed_ms=embed_ms if primary is not None else 0.0,
                    face_count=len(faces),
                    has_competing_face=self.has_competing_face(faces, primary),
                )
            )
        return analyses

    @staticmethod
    def cosine_similarity(a: np.ndarray, b: np.ndarray) -> float:
        return float(np.clip(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9), -1.0, 1.0))

    def match(
        self,
        selfie: np.ndarray,
        reference: np.ndarray,
        selfie_analysis: FaceAnalysis | None = None,
        ref_analysis: FaceAnalysis | None = None,
    ) -> dict:
        """So khớp selfie ↔ ảnh chip NFC (DG2). Tái sử dụng FaceAnalysis nếu đã có."""
        a = selfie_analysis if selfie_analysis is not None else self.analyze(selfie)
        b = ref_analysis if ref_analysis is not None else self.analyze(reference)
        if a.embedding is None or b.embedding is None:
            reason = "Không phát hiện khuôn mặt trong ảnh selfie" if a.embedding is None else "Không phát hiện khuôn mặt trên thẻ CCCD hoặc chip NFC"
            return {
                "matched": False,
                "similarity": None,
                "threshold": FACE_MATCH_THRESHOLD,
                "reason": reason,
                "selfie": a.face and {"bbox": a.face.bbox, "score": round(a.face.score, 4)},
                "reference": b.face and {"bbox": b.face.bbox, "score": round(b.face.score, 4)},
                "latency": {"detect_ms": round(a.detect_ms + b.detect_ms, 2), "embed_ms": round(a.embed_ms + b.embed_ms, 2)},
            }
        sim = self.cosine_similarity(a.embedding, b.embedding)
        return {
            "matched": bool(sim >= FACE_MATCH_THRESHOLD),
            "similarity": round(sim, 4),
            "threshold": FACE_MATCH_THRESHOLD,
            "reason": "So khớp thành công" if sim >= FACE_MATCH_THRESHOLD else "Độ khớp dưới ngưỡng",
            "selfie": {"bbox": a.face.bbox, "score": round(a.face.score, 4)},
            "reference": {"bbox": b.face.bbox, "score": round(b.face.score, 4)},
            "latency": {"detect_ms": round(a.detect_ms + b.detect_ms, 2), "embed_ms": round(a.embed_ms + b.embed_ms, 2)},
        }

    def _check_aux_frames(
        self,
        aux_frames: list[np.ndarray] | None,
        ref_embedding: np.ndarray,
        selfie_embedding: np.ndarray | None = None,
        aux_analyses: list[FaceAnalysis] | None = None,
    ) -> tuple[list[dict], bool]:
        """So khớp chéo các khung hình phụ chống đánh tráo người (anti-swap), có xét tới góc quay thử thách."""
        if not aux_frames and not aux_analyses:
            return [], True
        items = aux_analyses if aux_analyses is not None else [self.analyze(frame) for frame in (aux_frames or [])]
        aux_results: list[dict] = []
        all_ok = True
        min_ref_floor = max(0.24, FACE_MATCH_THRESHOLD - 0.16)
        min_selfie_floor = max(0.38, FACE_MATCH_THRESHOLD - 0.04)

        for i, a in enumerate(items):
            if a.embedding is None:
                # Khung phụ mờ/chuyển động quá mức không tách được embedding là
                # hiện tượng phổ biến ở khách thật (chụp ngay khoảnh khắc vừa
                # quay đầu) — KHÔNG tính là nghi vấn đánh tráo người. Đánh dấu
                # "inconclusive" và loại khỏi quyết định all_ok; phiên thiếu
                # bằng chứng liveness vẫn bị chặn ở verify_active_liveness_frames.
                aux_results.append({
                    "index": i,
                    "matched": True,
                    "inconclusive": True,
                    "similarity": None,
                    "reason": "Không thấy khuôn mặt rõ trong khung phụ — bỏ qua khỏi quyết định",
                })
                continue
            sim_ref = self.cosine_similarity(a.embedding, ref_embedding)
            if selfie_embedding is not None:
                sim_selfie = self.cosine_similarity(a.embedding, selfie_embedding)
                blended = 0.65 * sim_selfie + 0.35 * sim_ref
                ok = (
                    (sim_selfie >= min_selfie_floor and sim_ref >= min_ref_floor and blended >= (FACE_MATCH_THRESHOLD - 0.04))
                    or (sim_selfie >= 0.55 and sim_ref >= 0.20)
                )
                entry = {
                    "index": i,
                    "matched": bool(ok),
                    "similarity": round(sim_ref, 4),
                    "similarityToSelfie": round(sim_selfie, 4),
                    "blendedSimilarity": round(blended, 4),
                    "reason": "Khớp" if ok else "Khung phụ không khớp chủ thể",
                }
            else:
                ok = sim_ref >= FACE_MATCH_THRESHOLD
                entry = {
                    "index": i,
                    "matched": bool(ok),
                    "similarity": round(sim_ref, 4),
                    "reason": "Khớp" if ok else "Khung phụ không khớp chủ thể",
                }
            aux_results.append(entry)
            all_ok &= ok
        return aux_results, all_ok

    def match_multi(
        self,
        selfie: np.ndarray,
        reference: np.ndarray,
        aux_frames: list[np.ndarray] | None = None,
        selfie_analysis: FaceAnalysis | None = None,
        ref_analysis: FaceAnalysis | None = None,
        aux_analyses: list[FaceAnalysis] | None = None,
        burst_frames: list[np.ndarray] | None = None,
        burst_analyses: list[FaceAnalysis] | None = None,
    ) -> dict:
        """So khớp chéo chống ĐÁNH TRÁO NGƯỜI (anti-swap), kết hợp gộp burst theo trọng số chất lượng."""
        effective_selfie = selfie_analysis if selfie_analysis is not None else self.analyze(selfie)
        effective_ref = ref_analysis if ref_analysis is not None else self.analyze(reference)
        fused_selfie_emb, burst_ok, burst_reason = self._fuse_burst_with_selfie(
            selfie, effective_selfie, burst_frames, burst_analyses
        )
        if not burst_ok:
            return {
                "matched": False,
                "similarity": 0.0,
                "threshold": FACE_MATCH_THRESHOLD,
                "reason": burst_reason,
                "selfie": effective_selfie.face and {"bbox": effective_selfie.face.bbox, "score": round(effective_selfie.face.score, 4)},
                "reference": effective_ref.face and {"bbox": effective_ref.face.bbox, "score": round(effective_ref.face.score, 4)},
                "auxFrames": [],
                "effectiveSelfieEmbedding": None,
            }
        effective_selfie_for_match = (
            FaceAnalysis(
                face=effective_selfie.face,
                embedding=fused_selfie_emb,
                detect_ms=effective_selfie.detect_ms,
                embed_ms=effective_selfie.embed_ms,
                face_count=effective_selfie.face_count,
                has_competing_face=effective_selfie.has_competing_face,
            )
            if fused_selfie_emb is not None
            else effective_selfie
        )
        base = self.match(
            selfie,
            reference,
            selfie_analysis=effective_selfie_for_match,
            ref_analysis=effective_ref,
        )
        base["effectiveSelfieEmbedding"] = fused_selfie_emb
        if (not aux_frames and not aux_analyses) or effective_ref.embedding is None or base.get("similarity") is None:
            base["auxFrames"] = []
            return base

        aux_results, all_ok = self._check_aux_frames(
            aux_frames,
            effective_ref.embedding,
            selfie_embedding=effective_selfie_for_match.embedding,
            aux_analyses=aux_analyses,
        )
        base["auxFrames"] = aux_results
        if not all_ok:
            base["matched"] = False
            base["reason"] = "Phát hiện khung hình phụ không khớp chủ thể — nghi ngờ đánh tráo người"
        elif aux_results and effective_selfie_for_match.embedding is not None and effective_ref.embedding is not None:
            clean_aux_embs = [
                aux_analyses[entry["index"]].embedding
                for entry in aux_results
                if aux_analyses is not None
                and entry.get("index") is not None
                and entry["index"] < len(aux_analyses)
                and aux_analyses[entry["index"]].embedding is not None
                and float(entry.get("similarityToSelfie") or 0.0) >= 0.70
            ]
            sim = float(base.get("similarity") or 0.0)
            effective_sim = sim
            if clean_aux_embs:
                mean_aux = np.mean(np.stack(clean_aux_embs, axis=0), axis=0)
                mean_aux = mean_aux / max(float(np.linalg.norm(mean_aux)), 1e-9)
                centroid = 0.75 * effective_selfie_for_match.embedding + 0.25 * mean_aux
                centroid = centroid / max(float(np.linalg.norm(centroid)), 1e-9)
                centroid_sim = self.cosine_similarity(centroid, effective_ref.embedding)
                effective_sim = max(effective_sim, centroid_sim)
            best_aux_sim = max(
                (
                    float(entry["similarity"])
                    for entry in aux_results
                    if entry.get("similarity") is not None
                    and float(entry.get("similarityToSelfie") or 0.0) >= 0.65
                ),
                default=sim,
            )
            if best_aux_sim > effective_sim:
                effective_sim = 0.85 * effective_sim + 0.15 * best_aux_sim
            if effective_sim > sim:
                base["similarity"] = round(effective_sim, 4)
                base["matched"] = bool(effective_sim >= FACE_MATCH_THRESHOLD)
                base["reason"] = "So khớp thành công" if base["matched"] else "Độ khớp dưới ngưỡng"
        return base

    def match_embedding(
        self,
        selfie: np.ndarray,
        ref_embedding: np.ndarray,
        aux_frames: list[np.ndarray] | None = None,
        selfie_analysis: FaceAnalysis | None = None,
        aux_analyses: list[FaceAnalysis] | None = None,
        burst_frames: list[np.ndarray] | None = None,
        burst_analyses: list[FaceAnalysis] | None = None,
    ) -> dict:
        """So khớp 1:1 selfie (+ burst + aux_frames) với vector 512-d đã lưu sau eKYC."""
        a = selfie_analysis if selfie_analysis is not None else self.analyze(selfie)
        if a.embedding is None:
            return {
                "matched": False,
                "similarity": None,
                "threshold": FACE_MATCH_THRESHOLD,
                "reason": "Không phát hiện khuôn mặt trong ảnh selfie",
                "selfie": None,
                "reference": {"storedTemplate": True},
                "auxFrames": [],
                "latency": {"detect_ms": round(a.detect_ms, 2), "embed_ms": round(a.embed_ms, 2)},
            }
        fused_selfie_emb, burst_ok, burst_reason = self._fuse_burst_with_selfie(
            selfie, a, burst_frames, burst_analyses
        )
        if not burst_ok or fused_selfie_emb is None:
            return {
                "matched": False,
                "similarity": 0.0,
                "threshold": FACE_MATCH_THRESHOLD,
                "reason": burst_reason or "Khung hình burst không hợp lệ",
                "selfie": a.face and {"bbox": a.face.bbox, "score": round(a.face.score, 4)},
                "reference": {"storedTemplate": True},
                "auxFrames": [],
                "latency": {"detect_ms": round(a.detect_ms, 2), "embed_ms": round(a.embed_ms, 2)},
            }
        norm_ref = ref_embedding.astype(np.float32)
        norm_ref = norm_ref / max(float(np.linalg.norm(norm_ref)), 1e-9)
        sim = self.cosine_similarity(fused_selfie_emb, norm_ref)
        base = {
            "matched": bool(sim >= FACE_MATCH_THRESHOLD),
            "similarity": round(sim, 4),
            "threshold": FACE_MATCH_THRESHOLD,
            "reason": "So khớp thành công" if sim >= FACE_MATCH_THRESHOLD else "Độ khớp dưới ngưỡng",
            "selfie": {"bbox": a.face.bbox, "score": round(a.face.score, 4)},
            "reference": {"storedTemplate": True},
            "effectiveSelfieEmbedding": fused_selfie_emb,
            "latency": {"detect_ms": round(a.detect_ms, 2), "embed_ms": round(a.embed_ms, 2)},
        }
        aux_results, all_ok = self._check_aux_frames(
            aux_frames,
            norm_ref,
            selfie_embedding=fused_selfie_emb,
            aux_analyses=aux_analyses,
        )
        base["auxFrames"] = aux_results
        if aux_results and not all_ok:
            base["matched"] = False
            base["reason"] = "Phát hiện khung hình phụ không khớp chủ thể — nghi ngờ đánh tráo người"
        elif aux_results and all_ok:
            # Nếu khung phụ cùng chủ thể rõ nét (sim_selfie >= 0.72) có vector ổn định,
            # tính centroid chuẩn L2 (0.75 * selfie + 0.25 * mean_clean_aux) để khử nhiễu đơn khung.
            clean_aux_embs = [
                aux_analyses[entry["index"]].embedding
                for entry in aux_results
                if aux_analyses is not None
                and entry.get("index") is not None
                and entry["index"] < len(aux_analyses)
                and aux_analyses[entry["index"]].embedding is not None
                and float(entry.get("similarityToSelfie") or 0.0) >= 0.72
            ]
            effective_sim = sim
            if clean_aux_embs:
                mean_aux = np.mean(np.stack(clean_aux_embs, axis=0), axis=0)
                mean_aux = mean_aux / max(float(np.linalg.norm(mean_aux)), 1e-9)
                centroid = 0.75 * fused_selfie_emb + 0.25 * mean_aux
                centroid = centroid / max(float(np.linalg.norm(centroid)), 1e-9)
                centroid_sim = self.cosine_similarity(centroid, norm_ref)
                effective_sim = max(effective_sim, centroid_sim)
            best_aux_sim = max(
                (
                    float(entry["similarity"])
                    for entry in aux_results
                    if entry.get("similarity") is not None
                    and float(entry.get("similarityToSelfie") or 0.0) >= 0.65
                ),
                default=sim,
            )
            if best_aux_sim > effective_sim:
                effective_sim = 0.85 * effective_sim + 0.15 * best_aux_sim
            if effective_sim > sim:
                base["similarity"] = round(effective_sim, 4)
                base["matched"] = bool(effective_sim >= FACE_MATCH_THRESHOLD)
                base["reason"] = "So khớp thành công" if base["matched"] else "Độ khớp dưới ngưỡng"
        return base
