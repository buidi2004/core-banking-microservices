# Báo cáo phân tích: Luồng eKYC & Nhận diện khuôn mặt

> **Ngày lập:** 2026-12-07
> **Phạm vi khảo sát:**
> - `backend/services/ekyc-service` (~5.250 dòng Java)
> - `backend/services/ai-inference-service` (~2.940 dòng Python)
> - `packages/ekyc_sdk` (~8.160 dòng Dart/Kotlin)
> - `mobile/lib/presentation/screens/profile_ekyc`, `mobile/lib/data/datasources/remote/ekyc_ai_remote_datasource.dart`
> - `backend/services/identity-service` (phần biometric token)
>
> **Phương pháp:** truy vấn knowledge graph (`graphify query/path/explain`) trước, sau đó đọc trực tiếp source đã định vị. Không có thay đổi code nào được thực hiện.

---

## Mục lục

1. [Kiến trúc tổng thể](#1-kiến-trúc-tổng-thể)
2. [Luồng nghiệp vụ end-to-end](#2-luồng-nghiệp-vụ-end-to-end)
3. [Hợp đồng API](#3-hợp-đồng-api)
4. [Công nghệ AI & thị giác máy tính](#4-công-nghệ-ai--thị-giác-máy-tính)
5. [Phân tích code phía ekyc-service](#5-phân-tích-code-phía-ekyc-service)
6. [Bảo mật & tuân thủ](#6-bảo-mật--tuân-thủ)
7. [Kiểm thử & vận hành](#7-kiểm-thử--vận-hành)
8. [Điểm mạnh](#8-điểm-mạnh)
9. [Rủi ro & phát hiện từ code](#9-rủi-ro--phát-hiện-từ-code)
10. [Khuyến nghị ưu tiên](#10-khuyến-nghị-ưu-tiên)
11. [Bản đồ file tham chiếu nhanh](#11-bản-đồ-file-tham-chiếu-nhanh)

---

## 1. Kiến trúc tổng thể

Luồng eKYC **không còn nằm ở identity-service** như mô tả trong `AGENTS.md`; code đã tách thành service riêng (xem comment `KycWorkflowController.java:18`). Đây là điểm lệch tài liệu cần cập nhật.

```
Flutter app ──HTTPS/JWT──> API Gateway :8080
                                │  /api/v1/ekyc/**, /api/v1/kyc/**
                                ▼
                        ekyc-service :8091  (Spring Boot, stateful)
             ┌──────────────┬───────────┼────────────┬──────────────┐
             ▼              ▼           ▼            ▼              ▼
        PostgreSQL      Redis db2    MinIO        RabbitMQ        Kafka
      (ewallet_ekyc_db) (session,   (ảnh CCCD/   (job OCR async,  (outbox:
                         nonce,      selfie)      webhook)         verification
                         backoff)                                  completed)
             │
             │ gRPC :50051 (mTLS optional + token nội bộ)
             ▼
   ai-inference-service :8900/:50051 (Python, stateless, read-only FS)
      SCRFD-10G → ArcFace r50 → MiniFASNetV2 → PAD-L2 → OCR/MRZ
             ▲
             │ HMAC-signed biometricProof
        identity-service :8081  (/security/biometric/verify → biometricToken)
```

Điểm thiết kế cốt lõi: **tách "AI thuần túy" khỏi "quyết định ngân hàng"**. `ai-inference-service` không có DB, không lưu ảnh, không chứa rule nghiệp vụ (`app/config.py:1-5`, `app/services/inference_engine.py:1-5`). Toàn bộ quyết định APPROVED / MANUAL_REVIEW / REJECTED nằm ở `EkycDecisionEngine`.

---

## 2. Luồng nghiệp vụ end-to-end

### 2.1 Onboarding eKYC (4 bước trên mobile)

`mobile/lib/presentation/screens/profile_ekyc/ekyc_screens.dart:38` mô tả state machine:

| Bước | Việc xảy ra | Nơi xử lý |
|---|---|---|
| 1 | Auto-scan 2 mặt CCCD (camera native, đọc QR + OCR tiếng Việt + MRZ) | `EkycCardAutoScannerView` (SDK, offline) |
| 2 | Đọc chip NFC: DG1, **DG2 (ảnh chân dung)**, DG13, EF.SOD, bằng chứng PA | `ChipReaderService` (SDK, offline) |
| 3 | Active liveness + chụp selfie + 3 khung phụ + camera attestation | `EkycCameraView` + ML Kit + `CameraAttestationCollector` |
| 4 | Gửi verify lên server, nhận decision | `EkycAiRemoteDataSource` → ekyc-service |

Chuỗi gọi server (bước 3–4):

1. `POST /api/v1/ekyc/ai/session` → `KycWorkflowController.createSession` → `EkycOrchestrationService.createSession` (`:87`)
   - Sinh `sessionId` (UUID), nonce 16 byte `SecureRandom`, **3 challenge ngẫu nhiên** (`blink` + `turn_left|turn_right` + `smile`), TTL 900s.
   - Redis hash `ekyc:session:{id}` + ghi `ekyc_sessions.nonce_hash` (SHA-256) xuống Postgres.
2. `POST /api/v1/ekyc/ai/verify` với envelope `{sessionId, nonce, wrappedKey, nonceB64, ciphertext}`.
3. Server (`EkycOrchestrationService.verifyOnboarding`, `:118`) thực hiện **8 lớp kiểm tra tuần tự**:

```
validateAndConsume (Redis Lua, atomic)
   → rate limit / backoff
   → giải mã hybrid payload
   → camera attestation
   → NFC Passive Authentication
   → gRPC CheckLiveness + MatchFace
   → EkycDecisionEngine.evaluateOnboarding
   → persist (MinIO + Postgres + outbox + async jobs)
   → sync identity-service
```

### 2.2 Xác thực khuôn mặt giao dịch (QĐ 2345/QĐ-NHNN)

`mobile/lib/presentation/widgets/qd2345_biometric_helper.dart:24-39` kích hoạt khi **amount ≥ 10tr** hoặc **lũy kế ngày > 20tr** (hoặc ngưỡng user tự bật).

Server: `EkycOrchestrationService.verifyFaceTransaction` (`:323`)
- Không gửi ảnh CCCD, chỉ selfie + auxFrames.
- Lấy **embedding 512-d đã lưu** trong `biometric_templates`; nếu thiếu thì backfill từ identity-service (`resolveOrBackfillEmbedding`, `:534`).
- Khớp 1:1 bằng cosine, rồi ký `biometricProof`.

`biometricProof` = **HMAC-SHA256** trên payload base64 (`BiometricProofSigner.java:31`), chứa `userId, sessionId, sim, liveness, exp, jti, purpose, deviceId`. Identity-service xác minh chữ ký + claims + **chống replay 2 lớp Redis** (`sessionId` và `jti`, `SecurityBiometricController.java:77-92`) rồi cấp `biometricToken` (JWT, TTL 120s).

---

## 3. Hợp đồng API

| Endpoint | Auth | Chức năng |
|---|---|---|
| `POST /api/v1/ekyc/ai/session` | Gateway JWT + `X-Ekyc-Gateway-Key` | Tạo phiên + challenge |
| `POST /api/v1/ekyc/ai/verify` | như trên | eKYC onboarding |
| `POST /api/v1/ekyc/ai/face-verify` | như trên | QĐ 2345 |
| `POST /api/v1/ekyc/sessions/{id}/ocr` | `X-User-Id` | OCR đồng bộ (2 mặt) |
| `GET /api/v1/ekyc/ai/health` | công khai nội bộ | GPU/provider/model/threshold |
| `GET /api/v1/ekyc/ai/metrics` | Gateway key | p50/p95, decision mix, error codes |
| `POST /api/v1/kyc/submit` | JWT | Hồ sơ KYC thủ công (legacy) |
| `PUT /api/v1/kyc/{id}/review` | JWT + role MANAGER/ADMIN/TELLER | Hậu kiểm |
| `DELETE /api/v1/internal/ekyc/users/{id}` | `X-Internal-Key` | Xóa dữ liệu khi xóa tài khoản |
| `POST /api/v1/security/biometric/verify` | JWT (identity) | Đổi proof → biometricToken |

Gateway: `application.yml:122` route `/api/v1/ekyc/**`, `:246` route `/api/v1/kyc/**`; filter JWT **xóa header** `X-Ekyc-Gateway-Key` do client gửi và tự chèn lại (`JwtAuthenticationFilter.java:135`) — chống giả mạo khóa nội bộ.

---

## 4. Công nghệ AI & thị giác máy tính

### 4.1 Bộ model (ONNX Runtime, CUDA)

| Năng lực | Model | Vai trò | Cấu hình |
|---|---|---|---|
| `face_detector` | `det_10g.onnx` — **SCRFD-10G** | Phát hiện mặt + 5 landmark | 640×640 letterbox, stride 8/16/32, 2 anchor/ô |
| `face_recognizer` | `w600k_r50.onnx` — **ArcFace R50** | Embedding 512-d, L2-norm | 112×112, Umeyama 5-point + flip TTA |
| `liveness` | `minifasnet_v2.onnx` | PAD thụ động 3 lớp (print/live/replay) | crop vuông 2.7× tâm mặt → 80×80 |
| `ocr` | `ocr_det_vi.onnx` + `ocr_rec_vi.onnx` | OCR CCCD (tùy chọn) | PaddleOCR-style det + CTC decode |

Tham chiếu: `app/config.py:40-56`, `app/services/face_pipeline.py:1-10`.

### 4.2 Chi tiết kỹ thuật đáng chú ý

**a) SCRFD decode tự viết bằng NumPy** (`face_pipeline.py:163-252`)
- Không dùng package `insightface` (tránh build Cython), tự decode `distance2bbox` chuẩn InsightFace, anchor trùng tâm thay vì lệch nửa stride.
- Ba tầng fallback thực dụng: ngưỡng `0.40` → `0.25` → **CLAHE** cho ảnh chip CCCD tối/mờ (`:166-174`).
- NMS IoU 0.4 tự cài (`:255-270`).

**b) ArcFace với flip TTA + batch GPU** (`:276-320`)
- Căn 5 điểm mốc về template ArcFace, cân bằng sáng khi mean L < 85, chạy **original + ảnh lật trong cùng 1 forward pass**, cộng vector rồi chuẩn hóa lại L2 → tăng ổn định với góc nghiêng nhẹ.
- `embed_many` gộp selfie + tối đa 3 aux frame vào 1 batch, giảm số lần launch CUDA.

**c) PAD 3 tầng** (chống giả mạo)
1. **MiniFASNetV2** phân loại 3 lớp; multi-frame lấy `agg = max(primary×0.92, 0.7×primary + 0.3×median)` và chặn frame-splicing khi `min_live ≤ 0.12` (`:455-511`).
2. **PAD Level 2** (`:539-624`):
   - *Temporal MAD* < 1.2 → ảnh tĩnh/lặp frame (`EKYC_STATIC_SPOOF`).
   - *Histogram correlation* < −0.35 → nghi ghép video (`EKYC_TEMPORAL_SPLICE_DETECTED`).
   - *FFT moiré* ratio > 0.72 và z-score > 8.5 → replay màn hình (`EKYC_REPLAY_MOIRE_DETECTED`).
3. **Active liveness phía server** (`verify_active_liveness_frames`, `:626-675`): đo `yaw_ratio`, `mouth_ratio` từ landmark SCRFD, yêu cầu biên độ quay đầu ≥ 0.045 và mở miệng ≥ 0.020 — không tin hoàn toàn kết quả client.

**d) Image Quality Assessment** (`image_quality.py`)
- Độ nét Laplacian ≥ 18 trên crop chuẩn hóa 224×224, brightness 40–228, clipping highlight ≤ 30%, shadow ≤ 42%, lệch sáng 2 bên ≤ 48%, saturation 6–175, face ratio 0.16–0.85, roll ≤ 20°.
- **Phát hiện khẩu trang/kính râm** bằng heuristic HSV + LAB (`_check_occlusion`, `:29-130`) — phân biệt râu đen với khẩu trang đen, khẩu trang trắng/xám/màu.

**e) OCR & MRZ** (`ocr_pipeline.py`)
- Parser **ICAO 9303 TD1** có verify check digit và tự sửa lỗi lóa sáng (`O→0, I→1, S→5, B→8`), `:26-108`.
- Fallback regex CCCD 12 số + nhãn tiếng Việt (`họ và tên`, `quê quán`, `thường trú`).
- Chế độ suy giảm: thiếu weights → trả `OCR_MODEL_NOT_CONFIGURED`, **không chặn** pipeline face/liveness (`:187-214`).

**f) Model registry & truy vết** (`model_registry.py`, `inference_engine.py`)
- Mọi response gRPC đều kèm `model_versions[]` gồm `modelName`, `modelVersion`, **`modelSha256` (16 hex)**, `executionProvider` → lưu vào `ekyc_step_results.model_versions_json` và `ekyc_audit_logs`, đủ điều kiện audit mô hình.

---

## 5. Phân tích code phía ekyc-service

### 5.1 Phiên & chống replay — `EkycSessionService.java`
- **Redis Lua script nguyên tử** kiểm tra `used`, `nonce`, `userId` và set `used=1` trong 1 lệnh (`:36-50`) → loại bỏ race condition giữa 2 request song song.
- Backoff lũy thừa: từ lần sai thứ 2, delay `min(2^(n-2), 30)` giây (`RECORD_FAILURE_SCRIPT`, `:52-65`).
- Có **in-memory fallback** nhưng mặc định tắt (`allow-inmemory-session-fallback=false`) — đúng hướng production.
- Mọi lỗi được dịch thành thông điệp tiếng Việt rõ ràng; `EkycSessionException` → 401 ở `GlobalExceptionHandler`.

### 5.2 Mã hóa hybrid — `HybridPayloadDecryptor.java`
- **RSA-OAEP-SHA256** (MGF1-SHA256) unwrap khóa AES-256, **AES-GCM** nonce 12 byte, tag 128 bit.
- **AAD = `ekyc-session:{sessionId}`** (`:107-109`) → ciphertext bị "trói" vào phiên, không thể ghép sang phiên khác dù có khóa.
- Kiểm tra chặt: độ dài wrappedKey = modulus/8, nonce đúng 12 byte, key đúng 32 byte, plaintext ≤ 8 MB.
- Khóa riêng **chỉ tồn tại ở ekyc-service**, ai-inference-service không bao giờ thấy (`:30`).

### 5.3 Passive Authentication NFC — `PassiveAuthenticationService.java`
Đúng chuẩn ICAO 9303, 5 bước:
1. Unwrap TLV tag `0x77` → `CMSSignedData` (`:405`).
2. Verify chữ ký CMS bằng DSC (BouncyCastle).
3. Xây chuỗi tin cậy **PKIX CSCA → DSC** (`:196-226`).
4. So hash SHA-256/384/512 của từng EF.DGx với bảng hash trong EF.SOD (`:249-273`).
5. **Đối chiếu `chipPhoto` client gửi với ảnh trích từ EF.DG2**: so hash trước, nếu khác thì resize grayscale 32×32 và chấp nhận `MAD ≤ 8.0` (cho phép client re-encode PNG), `:504-540`.

Kết quả lưu vào `ekyc_nfc_pa_verifications` (DSC subject/serial/fingerprint, SOD hash, DG đã verify, cờ `chipPhotoMatched`).

### 5.4 Camera attestation — `CameraAttestationValidator.java`
- Chặn lens `EXTERNAL`, hardware level `EXTERNAL`, camera id chứa `virtual/vcam/obs/droidcam/iriun` (`:232-248`).
- Kiểm tra hook Frida/Xposed/LSPosed qua `/proc/self/maps` (thu thập ở `CameraAttestationCollector.kt:167-198`).
- **Chống inject frame**: timestamp cảm biến phải đơn điệu tăng, span ≥ 5ms khi có aux frame, jitter ≥ 5µs khi ≥ 4 mẫu (`:167-212`) — chặn luồng video tổng hợp nhịp đều tuyệt đối.

### 5.5 Decision Engine — `EkycDecisionEngine.java` (thuần nghiệp vụ, không I/O)

Thứ tự ưu tiên onboarding:

| # | Điều kiện | Kết quả | retryStep |
|---|---|---|---|
| 1 | Camera attestation fail | REJECTED | SELFIE |
| 2 | NFC PA fail | REJECTED | NONE |
| 3 | Không thấy mặt | REJECTED `EKYC_NO_FACE` | SELFIE |
| 4 | Nhiều mặt (≥ 25% diện tích mặt chính, score ≥ 0.5) | REJECTED | SELFIE |
| 5 | Chất lượng ảnh fail | REJECTED | SELFIE |
| 6 | CCCD hết hạn | REJECTED | NONE |
| 7 | PAD L2 fail | REJECTED | SELFIE |
| 8 | `!isLive && score ≤ 0.40` | REJECTED spoof | SELFIE |
| 9 | Aux frame không khớp + sim cao | MANUAL_REVIEW | NONE |
| 10 | Aux frame không khớp + sim thấp | REJECTED `IDENTITY_SWAP_SUSPECTED` | SELFIE |
| 11 | `sim < 0.40` | REJECTED | SELFIE |
| 12 | Challenge chưa đủ | REJECTED | SELFIE |
| 13 | `sim ≥ 0.52 && isLive` | **APPROVED** | — |
| 14 | còn lại | MANUAL_REVIEW | NONE |

Ngưỡng cấu hình: `face-match 0.42`, `manual-review 0.40`, `auto-approve 0.52`, `liveness 0.60` (`EkycProperties.java:20-23`, `application.yml`). Hậu kiểm thủ công **từ chối duyệt** nếu liveness < 0.60 (`:619`).

### 5.6 Lưu trữ & dữ liệu — `V1__init_ekyc_db.sql`
- `ekyc_applications`: số CCCD **mask + SHA-256**, object key MinIO, `ocr_extracted_data`, `nfc_data`, điểm số, PA status/DSC.
- `biometric_templates`: embedding JSON theo `user_id`, kèm model name/version/sha.
- `ekyc_step_results`: từng bước + latency + model versions.
- `ekyc_audit_logs`: ai làm gì, IP, model versions.
- `ekyc_outbox_events`: transactional outbox, relay 500ms (`OutboxRelay.java:36`), tối đa 5 retry.

---

## 6. Bảo mật & tuân thủ

| Cơ chế | Triển khai | Đánh giá |
|---|---|---|
| Mã hóa đường truyền dữ liệu sinh trắc | RSA-OAEP-SHA256 + AES-256-GCM + AAD phiên | Tốt, đúng chuẩn ngân hàng |
| Chống replay phiên | Redis Lua atomic + nonce một lần + TTL 900s | Tốt |
| Chống replay chứng từ giao dịch | HMAC proof + Redis `sessionId` & `jti` single-use | Tốt |
| Zero-persistence phía AI | Không DB/đĩa, `read_only: true`, tmpfs | Tốt |
| Chống SSRF / image bomb | Allowlist prefix MinIO, cấm redirect, chặn link-local 169.254.169.254, SHA-256 verify, giới hạn 10MP/4096px | Tốt |
| Log không lộ PII | Filter che `X-Amz-*` presigned query (`main.py:34-42`) | Tốt |
| Mã hóa nội bộ | mTLS optional + `x-internal-service-token` so sánh `hmac.compare_digest` | Tốt (mTLS mặc định tắt) |
| Xóa dữ liệu khi xóa tài khoản | `DELETE /api/v1/internal/ekyc/users/{id}` xóa 3 bảng | Tốt |
| Rate limit | Backoff lũy thừa theo userId | Tốt nhưng chỉ sau khi payload đã giải mã |

---

## 7. Kiểm thử & vận hành

- **Java:** 30 test (EkycControllers 7, EkycService 5, Gate0Ports 3, CameraAttestation 8, PassiveAuth 7).
- **Python:** 8 test: SSRF, SHA-256 presigned, MRZ TD1, image bomb, PII filter, fused embedding, HTTP routes, **gRPC roundtrip đủ 4 capability**.
- **Dart/Kotlin SDK:** ~70 test (MRZ, DG13, NFC channel, camera pipeline, card auto scanner, stress test).
- **Metrics:** `EkycMetricsRecorder` cửa sổ 2000 mẫu, p50/p95, **SLA 1500ms**, đếm auto-approve và error code; **không lưu điểm sinh trắc/PII** (`:15`).
- **Tài nguyên:** ekyc-service `mem_limit 384m`, JVM tinh chỉnh cho container nhỏ; AI service `1536m` + 1 GPU, GPU mem limit 1536MB (mục tiêu GTX 1650 4GB).

---

## 8. Điểm mạnh

1. **Ranh giới kiến trúc rất rõ**: AI stateless ↔ orchestrator stateful ↔ decision engine thuần. Dễ test, dễ thay model.
2. **Phòng thủ nhiều lớp**: crypto → session replay → camera attestation → NFC PA → PAD 3 tầng → active liveness server-side → decision engine. Kẻ tấn công phải vượt qua gần như toàn bộ chuỗi.
3. **Chất lượng kỹ thuật AI cao**: tự decode SCRFD, flip TTA, batch embedding, CLAHE fallback, occlusion detection, MRZ check digit — vượt mức "demo".
4. **Truy vết mô hình**: mọi response gắn SHA-256 model, lưu vào step results + audit log — đáp ứng yêu cầu giải trình.
5. **Xử lý lỗi thực dụng**: retryStep hướng dẫn client chụp lại đúng bước; 401 → tạo phiên mới; không bịa kết quả thành công (`ekyc_screens.dart:364-365, 496`).
6. **Tuân thủ QĐ 2345** được mã hóa thành code: ngưỡng 10tr/20tr, proof ngắn hạn, single-use, gắn `deviceId`.

---

## 9. Rủi ro & phát hiện từ code

### Cao

1. **`runOcrStep` không kiểm tra quyền sở hữu phiên** (`EkycOrchestrationService.java:474`). Hàm nhận `sessionId` + `X-User-Id` nhưng **không gọi `validateAndConsume`** và không đối chiếu phiên thuộc user nào; ảnh được ghi vào MinIO theo `userId` do caller khai báo. Người dùng đã đăng nhập có thể (a) ghi ảnh vào "thư mục" user khác, (b) đốt tài nguyên GPU không giới hạn. *Khuyến nghị: bắt buộc session hợp lệ + ownership + rate limit.*
2. **Camera attestation & NFC PA mặc định "non-strict"** (`application.yml:159, 155`). Thiếu bằng chứng → `Status.SKIPPED` thay vì reject, và `evaluatePreChecks` chỉ chặn khi `passed()==false`. Trên production, kẻ tấn công bỏ qua `cameraAttestation`/`paEvidence` sẽ **không bị phát hiện**. *Khuyến nghị: bật strict cho production, chỉ hạ ở dev.*
3. **`submitKyc` legacy tin tưởng URL ảnh do client gửi** (`:498-532`): không liveness, không so khớp, có thể tạo hồ sơ PENDING với `frontImageUrl` tùy ý. Là bề mặt tấn công/dữ liệu rác. *Khuyến nghị: giới hạn role, hoặc bỏ hẳn.*

### Trung bình

4. **Ghi đè biometric template khi MANUAL_REVIEW.** `saveFusedBiometricTemplate` được gọi trong nhánh `decision != REJECTED` (`:270`), tức cả khi hồ sơ chỉ ở mức hậu kiểm. Một lần re-KYC "ranh giới" có thể **thay thế embedding đã VERIFIED** bằng vector fused 70% selfie + 30% ảnh CCCD → trôi dần mẫu sinh trắc. *Khuyến nghị: chỉ cập nhật template khi APPROVED, hoặc lưu phiên bản + rollback.*
5. **Backfill template "legacy" gán nhãn model sai.** `resolveOrBackfillEmbedding` (`:548-554`) lưu vector lấy từ identity-service với `modelName=w600k_r50.onnx` và version `@legacy-sync` — không xác thực vector đó do model nào sinh ra. Nếu đó là model khác, cosine similarity **không còn hiệu lực**. *Khuyến nghị: lưu model gốc, hoặc từ chối backfill khi không rõ nguồn.*
6. **Hạ tier khi re-KYC thất bại.** `targetTier = APPROVED ? VERIFIED : UNVERIFIED` (`:272`) rồi gọi `syncKycOutcome` — user đang VERIFIED làm lại eKYC và rơi vào MANUAL_REVIEW sẽ bị identity-service **hạ xuống UNVERIFIED** ngay, trước khi hậu kiểm. *Khuyến nghị: không hạ tier tự động; chỉ nâng hoặc giữ.*
7. **PII trong response danh sách.** `getKycApplications` map `documentNumber` đầy đủ (`:1048`) dù DB đã có `document_number_masked`; `toKycResponseWithChip` trả cả `chipPhotoBase64` (ảnh chân dung) trong JSON trạng thái (`:601-611`). *Khuyến nghị: trả masked + endpoint ảnh riêng có audit (đã có `/kyc/images/{type}`).*
8. **Bỏ qua `challengesCompleted` khi null.** `challengesSatisfied` trả `true` nếu `completedObj == null` (`:94`). Server-side active liveness vẫn chặn qua aux frame, nên không phải lỗ hổng tuyệt đối, nhưng logic "fail-open" này trái nguyên tắc. *Khuyến nghị: mặc định false khi có challenge.*
9. **Async OCR "cross-check" không thực sự cross-check.** `EkycJobWorker.handleFullOcrCrossCheck` chỉ lưu `ocrExtractedData` nếu đang trống, **không so khớp** với số CCCD/tên mà client khai (`:93-110`). Tên job gây hiểu nhầm về mức đảm bảo.

### Thấp

10. `buildLivenessMap` hardcode `engine = "MiniFASNetV2+PAD-L2"` (`:994`) thay vì lấy từ `modelVersions` — sai lệch khi đổi model.
11. `AiInferenceGrpcClient.health()` không đi qua CircuitBreaker (`:190`) — chấp nhận được nhưng không nhất quán.
12. GPU bị **serialize toàn cục** bởi `self._gpu_lock` (`face_pipeline.py:74`), uvicorn 1 worker → throughput ~1 request/lần, p95 sẽ tăng mạnh khi đông. Cần benchmark tải thực tế (SLA 1500ms).
13. `EkycProperties` để lộ default `internalApiKey=""`, `proofSigningKey=""`; compose truyền qua env nhưng nếu thiếu thì lỗi chỉ xuất hiện lúc chạy (đã có `EkycStartupValidator` — nên mở rộng kiểm tra).
14. Không có test riêng cho `EkycDecisionEngine` (chỉ test gián tiếp qua service). Đây là component quyết định nghiệp vụ quan trọng nhất — nên có bảng test theo từng dòng của bảng quyết định ở mục 5.5.

---

## 10. Khuyến nghị ưu tiên

| Ưu tiên | Hành động |
|---|---|
| P0 | Thêm kiểm tra session + ownership + rate limit cho `/sessions/{id}/ocr` |
| P0 | Bật `EKYC_CAMERA_ATTESTATION_STRICT=true`, `EKYC_NFC_CSCA_STRICT=true` ở production; thêm health check khởi động cảnh báo nếu đang non-strict |
| P0 | Chỉ lưu/ghi đè `biometric_templates` khi decision = APPROVED; không hạ kycTier tự động |
| P1 | Vô hiệu hóa hoặc khóa role `submitKyc` legacy |
| P1 | Trả `documentNumberMasked` trong mọi response danh sách; bỏ base64 ảnh khỏi JSON trạng thái |
| P1 | Viết test suite cho `EkycDecisionEngine` (14 nhánh) + test replay race cho Redis Lua |
| P2 | Thêm `modelVersion` gốc vào template backfill; từ chối nếu không xác định |
| P2 | Đổi `challengesSatisfied` sang fail-closed; đồng bộ `engine` từ model registry |
| P2 | Benchmark GPU concurrency (đo p95 với 5–10 request đồng thời), cân nhắc batch/queue hoặc worker thứ 2 |
| P3 | Cập nhật `AGENTS.md`: eKYC thuộc `ekyc-service:8091`, thêm `ai-inference-service`, port/DB/Redis/MinIO liên quan |

---

## 11. Bản đồ file tham chiếu nhanh

```
backend/services/ekyc-service/src/main/java/com/fintech/ekyc/
├─ controller/KycWorkflowController.java          # /api/v1/kyc/**
├─ controller/EkycCompatibilityController.java     # /api/v1/ekyc/ai/** (SDK contract)
├─ service/EkycOrchestrationService.java          # ⭐ điều phối toàn bộ (1064 dòng)
├─ service/EkycDecisionEngine.java                # ⭐ rule nghiệp vụ thuần
├─ service/EkycJobWorker.java                     # OCR async + webhook
├─ service/OutboxRelay.java                       # outbox → Kafka
├─ session/EkycSessionService.java                # Redis Lua nonce/replay/backoff
├─ crypto/HybridPayloadDecryptor.java             # RSA-OAEP + AES-GCM (AAD phiên)
├─ crypto/BiometricProofSigner.java               # HMAC proof QĐ 2345
├─ attestation/CameraAttestationValidator.java    # chống camera ảo/hook
├─ nfc/PassiveAuthenticationService.java          # ICAO 9303 PA + DG2 photo match
└─ grpc/AiInferenceGrpcClient.java                # gRPC + CircuitBreaker + Retry

backend/services/ai-inference-service/app/
├─ services/face_pipeline.py                      # ⭐ SCRFD + ArcFace + PAD L1/L2 + active liveness
├─ services/image_quality.py                      # IQA + occlusion
├─ services/ocr_pipeline.py                       # OCR ONNX + MRZ TD1
├─ services/inference_engine.py                   # coordinator, model_versions
├─ services/media_loader.py                       # giải mã RAM, SSRF/image-bomb
├─ grpc_server.py / api/routes.py                 # gRPC :50051 + HTTP :8900
└─ main.py                                        # warm-up, PII log filter

packages/ekyc_sdk/ (Flutter plugin)
├─ lib/src/crypto/hybrid_crypto_client.dart       # pointycastle AES-GCM + OAEP
├─ lib/src/api/ekyc_api_client.dart               # client contract
├─ lib/src/ui/ekyc_camera_view.dart               # camera UI + liveness
├─ lib/src/nfc/chip_reader_service.dart           # đọc DG1/DG2/DG13/SOD
└─ android/.../camera/{LivenessAnalyzer,CameraAttestationCollector}.kt
```

---

## Kết luận

Đây là một luồng eKYC mức **production-khá**, với chuỗi phòng thủ sâu và chất lượng AI vượt trung bình. Ba việc cần làm ngay để đóng khoảng cách "demo → vận hành thật":

1. Siết `runOcrStep` (session + ownership + rate limit).
2. Bật strict mode cho camera attestation và NFC CSCA.
3. Bảo vệ vòng đời `biometric_templates` + `kycTier` (chỉ cập nhật khi APPROVED, không tự hạ tier).
