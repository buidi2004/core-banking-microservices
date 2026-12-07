# 🏦 Sen Hồng Core Banking & E-Wallet Polyglot Microservices

[![Release APK](https://img.shields.io/badge/Release%20APK-v1.0.0--build.43-brightgreen.svg?logo=android&logoColor=white)](https://github.com/buidi2004/core-banking-microservices/releases/tag/v1.0.0-build.43)
[![CI/CD Pipeline](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions-blue.svg?logo=githubactions&logoColor=white)](https://github.com/buidi2004/core-banking-microservices/actions)
[![Polyglot](https://img.shields.io/badge/Microservices-20%20Runtime%20(%2B1%20Legacy)%20%7C%2010%20Languages-blueviolet.svg)](#-3-danh-mục-đầy-đủ-21-thư-mục-microservices-10-ngôn-ngữ)
[![Docker Compose](https://img.shields.io/badge/Docker%20Compose-35%20Containers%20(%2B1%20UI)-blue.svg?logo=docker&logoColor=white)](docker-compose.yml)
[![Java 17/25](https://img.shields.io/badge/Java-17%20%2F%2025-orange.svg?logo=openjdk&logoColor=white)](https://www.oracle.com/java/)
[![Android Native](https://img.shields.io/badge/Android%20Native-Kotlin%20%7C%20CameraX%201.6.2%20%7C%20JMRTD-3DDC84.svg?logo=android&logoColor=white)](#-4-mobile-client--android-native-ekyc-sdk)
[![Flutter](https://img.shields.io/badge/Flutter-3.19%2B-blue.svg?logo=flutter&logoColor=white)](mobile/README.md)
[![Apache Kafka](https://img.shields.io/badge/Apache%20Kafka-KRaft-black.svg?logo=apachekafka&logoColor=white)](https://kafka.apache.org/)
[![RabbitMQ](https://img.shields.io/badge/RabbitMQ-3-orange.svg?logo=rabbitmq&logoColor=white)](https://www.rabbitmq.com/)

> [!TIP]
> 📱 **Tài nguyên & Báo cáo chính thức:**
> - **Ứng dụng Android:** [**`sen-hong-bank-v1.0.0.apk`**](https://github.com/buidi2004/core-banking-microservices/releases/tag/v1.0.0-build.43) (bản local tại [`releases/senhong-bank-v0.1.apk`](releases/senhong-bank-v0.1.apk))
> - **Slide báo cáo 30 trang (HTML tương tác):** [`docs/reports/BAO_CAO_SLIDE_30_TRANG.html`](docs/reports/BAO_CAO_SLIDE_30_TRANG.html)
> - **Báo cáo PDF 30 trang:** [`docs/reports/Báo cáo Đồ án Sen Hồng Bank — 30 Trang (eKYC · NFC · Chatbot AI).pdf`](docs/reports/B%C3%A1o%20c%C3%A1o%20%C4%90%E1%BB%93%20%C3%A1n%20Sen%20H%E1%BB%93ng%20Bank%20%E2%80%94%2030%20Trang%20(eKYC%20%C2%B7%20NFC%20%C2%B7%20Chatbot%20AI).pdf)
> - **Báo cáo Word Nhóm 6:** [`docs/reports/BAO_CAO_NHOM_6_EKYC_NFC_CHATBOT_updated.docx`](docs/reports/BAO_CAO_NHOM_6_EKYC_NFC_CHATBOT_updated.docx)
> - **Sơ đồ kiến trúc tương tác:** [`docs/architecture/ewallet-system.html`](docs/architecture/ewallet-system.html)

---

## 📌 1. Tổng Quan Hệ Thống

**Sen Hồng Core Banking & E-Wallet** là nền tảng ngân hàng số và ví điện tử kiến trúc microservices đa ngôn ngữ (Polyglot), kết hợp hệ sinh thái **20 dịch vụ backend runtime** (cùng 1 dịch vụ tiền thân lưu model/chứng thư) trên **10 ngôn ngữ lập trình**, **35 container Docker Compose** (36 khi bật `kafka-ui`), **48 route API Gateway**, ứng dụng di động **Flutter + Android/iOS Native SDK** (`packages/ekyc_sdk`), và cổng giao dịch viên **React Teller Portal**.

### Các phân hệ chính

| Phân hệ | Quy mô & Công nghệ | Vai trò trọng tâm |
| :--- | :--- | :--- |
| **Core Banking Java** | 7 dịch vụ (Java 17/25, Spring Boot 3.2.5) | API Gateway (`:8080`), Identity, Wallet (Pessimistic Lock + gRPC `:9090`), Payment (Saga P2P + Outbox), Ledger (Sổ cái kép), Notification (STOMP/FCM/SMS), eKYC Orchestrator (`:8091`) |
| **AI Sinh trắc & Chatbot RAG** | 2 dịch vụ Python runtime (+1 legacy lưu model) | `ai-inference-service` (ONNX GPU cô lập mạng nội bộ gRPC `:50051`) & `chatbot-service` (FastAPI + `pgvector` Hybrid RRF + CRAG-lite + Gemini LLM) |
| **Khối Polyglot Mở Rộng** | 11 dịch vụ trên 8 ngôn ngữ (Wave 1–3) | Go (`risk-limit`, `card`), C# .NET 9 (`reconciliation`, `lending`), Rust (`card-auth-switch`, `crypto-signing-otp`), Node/TS (`fx-remittance`), Ruby (`aml-compliance`), PHP 8.3 (`lifestyle-vas`), Elixir (`realtime-chat-presence`), Kotlin (`savings-wealth`) |
| **Mobile & Native eKYC SDK** | Flutter (`182` file Dart, `75` file màn hình) + Kotlin/Swift Native | UI Liquid Glass, đọc chip NFC CCCD ICAO 9303 (JMRTD/CoreNFC), CameraX/AVFoundation chống video/frame injection, ML Kit OCR/Barcode, thông báo Native Android |
| **Teller Portal (Web)** | React 18.3 + TypeScript + Vite 5.3 + Tailwind 4 (`72` components) | Duyệt nạp quầy Maker-Checker 2 cấp, đối soát EOD, quản lý thẻ, khoản vay, AML, biểu đồ eKYC/tài khoản & CRUD Knowledge Base Chatbot |

---

## 🏛️ 2. Kiến Trúc Kỹ Thuật & Dữ Liệu

- **Database-per-Service & Polyglot Persistence (7 engine lưu trữ):** Tuyệt đối không `JOIN` chéo DB; tách biệt hoàn toàn theo miền nghiệp vụ:
  - **PostgreSQL 15/16:** 6 DB lõi (`:5433`–`:5437`, `:5440`) + `postgres-polyglot` (`:5439`, chứa 4 DB tách user cho Risk, Card, Reconciliation, Lending + Realtime, Crypto, Savings) + tùy chọn gộp [`deploy/docker-compose.postgres-consolidated.yml`](deploy/docker-compose.postgres-consolidated.yml) tiết kiệm RAM.
  - **pgvector (PostgreSQL 16):** `ewallet_chatbot_db` (`:5438`) lưu vector embedding `intfloat/multilingual-e5-small` và chỉ mục FTS tiếng Việt.
  - **CockroachDB (`v24.1.6`, `:26257`):** `ewallet_remittance_db` với mức cô lập `SERIALIZABLE` cho giao dịch ngoại hối/SWIFT.
  - **MongoDB 7 (`:27017`, replica set `rs0`):** `ewallet_aml_db` lưu hồ sơ giám sát AML, watchlist và case PCRT.
  - **MariaDB 11.4 (`:3306`):** `ewallet_lifestyle_db` phục vụ dịch vụ đối tác & VAS.
  - **Redis 7 (`:6379`) & MinIO S3 (`:9000`/`9001`):** Distributed lock, JWT blacklist, OTP, hybrid crypto session eKYC (`TTL 900s`) và lưu trữ ảnh/tài liệu eKYC.
- **Giao tiếp lai Đồng bộ – Bất đồng bộ:**
  - **Edge HTTP/WS:** Mọi client đi qua Spring Cloud Gateway (`:8080`) với 48 route, JWT Filter, Redis Token Blacklist, Circuit Breaker Resilience4j và ký header nội bộ `X-Internal-Key` / `X-Ekyc-Gateway-Key`.
  - **gRPC / Protobuf nội bộ:** `wallet-service` (`:9090`), `ai-inference-service` (`:50051`), `risk-limit-service` (`:9191`), `card-service` (`:9292`), `card-auth-switch` (`:9393`), `crypto-signing-otp-service` (`:9494`).
  - **Transactional Outbox Dual-Broker:** `payment-service` ghi `outbox_events` cùng transaction DB; `OutboxRelay` đẩy song song **RabbitMQ** (`:5672` / UI `:15672`, exchange `wallet.transaction.events` + DLQ) và **Apache Kafka KRaft** (`:9092` / `29092`).
- **Saga Orchestration & Sổ cái kép:**
  - `PaymentSagaOrchestrator` điều phối `RESERVE_BALANCE` → `DEBIT_WALLET` → `CREDIT_WALLET` kèm **Auto-Reversal** khi lỗi ở bước ghi có; khóa bi quan `SELECT ... FOR UPDATE` trên ví.
  - `ledger-service` ghi nhận `JournalEntry` & `LedgerPosting` bất biến, cưỡng chế $\sum \text{Debit} = \sum \text{Credit}$ ($\Delta = 0\text{ VND}$).
- **Contract-First (`contracts/`):** **33 tệp hợp đồng** (5 Protobuf `.proto`, 7 OpenAPI v1 `.yaml`, 10 Event JSON Schemas, 4 bộ test vectors, 2 golden snapshots, cấu hình `buf`) kiểm tra tự động qua `buf lint` và `contracts/scripts/validate_contracts.py`.

---

## ⚙️ 3. Danh Mục Đầy Đủ 21 Thư Mục Microservices (10 Ngôn Ngữ)

`backend/services/` gồm **20 dịch vụ runtime** (khai báo trong `docker-compose.yml` + `deploy/*.yml` và `run.sh`) và **1 dịch vụ tiền thân** (`ekyc-ai-service` giữ `models/` ONNX và `certs/` mount read-only vào cụm eKYC).

### A. Khối Core Banking & eKYC (Java 17/25 · Spring Boot 3.2.5)

| Dịch vụ | HTTP | gRPC | CSDL / Hạ tầng | Chức năng chính |
| :--- | :---: | :---: | :--- | :--- |
| `api-gateway` | `8080` | — | Redis `:6379` | Điểm vào duy nhất, 48 routes, xác thực JWT + Blacklist, gỡ header giả mạo, Circuit Breaker |
| `identity-service` | `8081` | — | `ewallet_identity_db` (`:5433`) | Đăng ký/đăng nhập, JWT, BCrypt PIN (strength 12), OTP Email/Redis, quản lý thiết bị & staff |
| `wallet-service` | `8082` | `9090` | `ewallet_wallet_db` (`:5434`) | Số dư ví, Pessimistic Lock, hạn mức, ánh xạ SĐT → `userId`, phát Kafka balance events |
| `payment-service` | `8083` | — | `ewallet_payment_db` (`:5435`) | P2P Saga Orchestrator, Outbox Dual-Broker, Maker-Checker nạp quầy, hóa đơn, xổ số, nguồn tiền |
| `ledger-service` | `8084` | — | `ewallet_ledger_db` (`:5436`) | Sổ cái kép bất biến (`JournalEntry`/`LedgerPosting`), chống duplicate, audit tài chính |
| `notification-service` | `8085` | — | `ewallet_notification_db` (`:5437`) | Push FCM, SMS Banking format, STOMP WebSocket, cầu nối tới realtime service |
| `ekyc-service` | `8091` | — | `ewallet_ekyc_db` (`:5440`), MinIO `:9000` | Điều phối quy trình eKYC QĐ 2345, hybrid crypto RSA-OAEP/AES-GCM, Passive Auth NFC (SOD/CSCA), `CameraAttestationValidator` |

### B. Khối AI Sinh Trắc & Chatbot RAG (Python 3.11 / 3.12 · FastAPI)

| Dịch vụ | HTTP | gRPC | CSDL / Hạ tầng | Chức năng chính |
| :--- | :---: | :---: | :--- | :--- |
| `ai-inference-service` | `8900` *(nội bộ)* | `50051` *(nội bộ)* | Stateless ONNX GPU (`ekyc-internal-net`, `read_only: true`) | Chạy GPU CUDA/ONNX: **SCRFD** (`det_10g.onnx`), **MiniFASNetV2** (`minifasnet_v2.onnx`), **ArcFace** (`w600k_r50.onnx`) & OCR; chặn SSRF URL ngoài MinIO |
| `chatbot-service` | `8000` *(loopback)* | — | `ewallet_chatbot_db` (`:5438`, `pgvector`) | RAG `multilingual-e5-small` + FTS RRF + Multi-Query + CRAG-lite + Semantic Cache 7 ngày + ReAct Tools + Gemini LLM (`gemini-3.5-flash-lite` / cascade `gemini-2.5-flash`), SSE stream |
| `ekyc-ai-service` *(tiền thân)* | — | — | Thư mục chia sẻ `models/` & `certs/` | Dịch vụ AI tiền thân & benchmark; hiện cung cấp model ONNX (`185 MB`) và khóa/chứng thư cho `ai-inference-service` & `ekyc-service` |

### C. Khối Polyglot Wave 1–3 (Go · C# .NET 9 · Rust · TypeScript · Ruby · PHP · Elixir · Kotlin)

| Wave | Ngôn ngữ / Runtime | Dịch vụ | HTTP | gRPC | CSDL / Hạ tầng | Chức năng chính |
| :---: | :--- | :--- | :---: | :---: | :--- | :--- |
| **W1** | **Go 1.26** | `risk-limit-service` | `8086` | `9191` | `ewallet_risk_db` (`:5439`), Redis, Kafka | Rule động, đánh giá rủi ro thời gian thực, velocity & hạn mức KYC |
| **W1** | **Go 1.26** | `card-service` | `8087` | `9292` | `ewallet_card_db` (`:5439`), Kafka | Phát hành/quản lý thẻ, khóa/mở thẻ, gọi gRPC `card-auth-switch` |
| **W1** | **C# .NET 9** | `reconciliation-service` | `8088` | — | `ewallet_reconciliation_db` (`:5439`), Quartz, Redis, Kafka | Đối soát EOD tự động, import sao kê, break lifecycle & dry-run |
| **W1** | **C# .NET 9** | `lending-service` | `8089` | — | `ewallet_lending_db` (`:5439`), Kafka | Hồ sơ vay, tính lịch trả nợ, giải ngân/thu nợ qua payment-service, kiểm tra rủi ro gRPC |
| **W2** | **Rust (2021)** | `card-auth-switch` | `8093` | `9393` | Stateless | Switch chuẩn hóa thẻ hiệu năng cao: ISO 8583, Luhn, EMV, PIN block |
| **W2** | **Node.js 22 / TS** | `fx-remittance-service` | `8094` | — | CockroachDB (`:26257`, `SERIALIZABLE`), Redis | Tỷ giá ngoại tệ FX & chuyển tiền quốc tế SWIFT kèm kiểm tra AML |
| **W2** | **Ruby 3.3 (Sinatra)** | `aml-compliance-service` | `8095` | — | MongoDB 7 (`:27017`, `rs0`), Redis, Kafka | Giám sát rửa tiền PCRT 400M, sàng lọc Watchlist, quản lý AML Case |
| **W2** | **PHP 8.3 (Apache)** | `lifestyle-vas-service` | `8096` | — | MariaDB 11.4 (`:3306`) | Tiện ích đời sống, voucher đối tác & dịch vụ giá trị gia tăng (VAS) |
| **W3** | **Elixir 1.17 (Phoenix)** | `realtime-chat-presence-service` | `8097` | — | `ewallet_realtime_db` (`:5439`) | Live Chat CSKH 2 chiều (`/ws-chat`), trạng thái online/presence |
| **W3** | **Rust** | `crypto-signing-otp-service` | `8098` | `9494` | `ewallet_crypto_db` (`:5439`), Redis | Smart OTP (TOTP/OCRA), ký số PKI Ed25519 & xuất biên lai ký số |
| **W3** | **Kotlin (Spring Boot 3.3.5)** | `savings-wealth-service` | `8099` | — | `ewallet_savings_db` (`:5439`) | Sổ tiết kiệm trực tuyến, tất toán/tái tục & tích hợp nạp rút ví |

---

## 📱 4. Mobile Client & Android Native (`mobile/` + `packages/ekyc_sdk/`)

Phần di động kết hợp ứng dụng Flutter (**Sen Hồng Bank**) với **tầng Android Native (Kotlin)** và **iOS Native (Swift)** chuyên sâu cho sinh trắc học, đọc chip CCCD và bảo mật thiết bị.

### 4.1. Android Native Host (`mobile/android/`)
- **Cấu hình build ([`mobile/android/app/build.gradle.kts`](mobile/android/app/build.gradle.kts)):** Package `com.senhong.sen_hong_bank`, `compileSdk 36`, `JVM 17`, bật R8/ProGuard (`isMinifyEnabled = true`, `isShrinkResources = true`) cho bản release, tích hợp `com.google.gms.google-services` cho Firebase Cloud Messaging.
- **`MainActivity.kt` (`FlutterFragmentActivity`):**
  - Kế thừa `FlutterFragmentActivity` để hỗ trợ xác thực sinh trắc học hệ điều hành (`local_auth` / `USE_BIOMETRIC`).
  - Khởi tạo `NotificationChannel` (`senhong_notifications`, `IMPORTANCE_HIGH`) trên Android 8+ cho biến động số dư realtime.
  - Cung cấp `MethodChannel` **`com.senhong.bank/notifications`** (`showNotification`) hỗ trợ Android 13+ (`POST_NOTIFICATIONS`), hiển thị thông báo `BigTextStyle` kèm deep-link payload.
- **Quyền phần cứng (`AndroidManifest.xml`):** `CAMERA`, `NFC`, `USE_BIOMETRIC`, `USE_FINGERPRINT`, `POST_NOTIFICATIONS`, `READ_MEDIA_IMAGES`.

### 4.2. Native eKYC SDK Plugin (`packages/ekyc_sdk/`)
Plugin nội bộ đóng gói toàn bộ pipeline camera, OCR, chống giả mạo và NFC ở tầng Native (Kotlin trên Android, Swift trên iOS), giao tiếp với Flutter qua **6 Platform Channels** khóa hợp đồng tại [`EkycSdkChannels.kt`](packages/ekyc_sdk/android/src/main/kotlin/com/senhong/ekyc_sdk/EkycSdkChannels.kt):
- `com.senhong.ekyc/nfc` & `com.senhong.ekyc/nfc_progress`
- `com.senhong.ekyc/camera` & `com.senhong.ekyc/camera_events`
- `com.senhong.ekyc/card_scanner` & `com.senhong.ekyc/card_scanner_events`

Chi tiết **3 phân hệ Android Native Kotlin** (`packages/ekyc_sdk/android/`, `compileSdk 36`, `minSdk 24`):

1. **Đọc chip NFC CCCD chuẩn ICAO 9303 (`nfc/`):**
   - `AndroidNfcModuleDelegate.kt`: Dùng `NfcAdapter.enableReaderMode` (`FLAG_READER_SKIP_NDEF_CHECK`), tinh chỉnh tham số cho chip NFC trên Samsung/Xiaomi/Pixel (watchdog `1200ms`, presence-check delay `3000ms`, settle delay `25ms`, `IsoDep` timeout `2500ms`).
   - `CccdJmrtdSession.kt`: Dùng `org.jmrtd:jmrtd:0.8.11`, `scuba-sc-android:0.1.2`, `bcprov-jdk18on:1.87`; hỗ trợ **PACE (CAN)** và **BAC (MRZ)** với cơ chế fallback tự động, đọc extended APDU (blocksize `2048` / stepdown `1024`), trích xuất `EF.CardAccess`, `EF.COM`, `EF.DG1`, `EF.DG2` (JPEG/JP2), `EF.DG11`, `EF.DG12`, `EF.DG13` và `EF.SOD` gửi backend xác thực chữ ký **CSCA Passive Authentication**.
2. **Pipeline CameraX + Chống Video/Frame Injection (`camera/`):**
   - `AndroidCameraModuleDelegate.kt`: Sử dụng **CameraX `1.6.2`** + `Camera2Interop` + `TextureRegistry.SurfaceTextureEntry` (zero-copy surface preview, loại bỏ vòng lặp xử lý pixel trên Dart và lỗi màn hình đen NV21 trên Samsung One UI, tránh xung đột `stopImageStream()`/`takePicture()`).
   - `FaceFrameQualityAnalyzer.kt`, `LivenessAnalyzer.kt` (**ML Kit Face Detection `16.1.7`**), `BurstFrameSelector.kt`, `ScreenBrightnessSession.kt`, `YuvToJpegConverter.kt`: Đánh giá chất lượng khuôn mặt, liveness chủ động, tăng sáng màn hình và chọn burst frame tối ưu.
   - `CameraAttestationCollector.kt`: Thu thập hồ sơ phần cứng Camera2 (`CameraCharacteristics`, độ phân giải, hardware level), sensor timestamp/exposure/ISO từng frame và tín hiệu runtime (phát hiện camera ảo/ngoài, debugger, accessibility overlay) để `ekyc-service` (`CameraAttestationValidator`) thẩm định chống inject frame/video.
3. **Quét CCCD & QR Tự Động (`card/`):**
   - `AndroidCardScannerDelegate.kt` + `CardFrameQualityAnalyzer.kt`: Dùng **ML Kit Text Recognition `16.0.1`** + **Barcode Scanning `17.3.0`** tự động bắt nét, trích xuất MRZ/QR và chụp mặt trước/mặt sau CCCD.
4. **Hỗ trợ iOS Native (`packages/ekyc_sdk/ios/`):**
   - `CoreNfcPassportReader.swift`, `OpenSslCryptoBridge.swift`, `IosCameraModuleDelegate.swift`, `IosCameraAttestationCollector.swift`, `IosCardScannerDelegate.swift` (AVFoundation + CoreNFC).
5. **Kiểm thử Native & Dart:**
   - **5 bộ Kotlin JUnit tests** (`packages/ekyc_sdk/android/src/test/kotlin/`) kiểm thử `CccdJmrtdSession`, active liveness, brightness, camera pipeline và card auto-scanner.
   - **14 bộ Dart tests** (`packages/ekyc_sdk/test/`) kiểm thử channel, MRZ parser, DG13 parser, fast CCCD session và burst bundle.

### 4.3. Ứng dụng Flutter (`mobile/`)
- **Quy mô:** **182 tệp Dart** trong `mobile/lib/`, **75 file màn hình** thuộc **16 phân hệ** (`auth`, `bills`, `cards`, `deposit_withdraw`, `history`, `home`, `lifestyle`, `more`, `profile_ekyc`, `promotions`, `qr`, `settings`, `shell`, `splash`, `support`, `transfer`).
- **Tính năng & UI:** Giao diện Liquid Glass (`liquid_glass_widgets`), `go_router` stateful shell tabs, `dio` + `IdempotencyInterceptor`, STOMP WebSocket realtime notification HUD, VietQR (`mobile_scanner`), Smart Search, Chatbot SSE streaming & biểu đồ tài chính.
- *(Ghi chú kiến trúc thực tế trong [`mobile/README.md`](mobile/README.md): tầng Presentation dùng `ValueNotifier`/`ChangeNotifier` và gọi `DataSource` trực tiếp ở nhiều luồng, đang tái cấu trúc dần theo chuẩn Clean Architecture).*

---

## 📁 5. Cấu Trúc Thư Mục Dự Án

```text
core-banking-microservices/
├── backend/
│   ├── common-library/              # Shared DTOs, event envelopes & common utilities
│   └── services/                    # 21 thư mục microservices (20 runtime + 1 ekyc-ai-service tiền thân)
├── mobile/                          # Ứng dụng Flutter Sen Hồng Bank (182 Dart files, 75 screen files)
│   └── android/                     # Android Native Host (MainActivity.kt, NotificationChannel, FCM, R8)
├── packages/ekyc_sdk/               # Native eKYC SDK Plugin: Kotlin (CameraX, ML Kit, JMRTD) & Swift (CoreNFC)
├── frontend/cash-deposit-portal/    # Teller Portal React 18 + TS + Vite 5 + Tailwind 4 (72 components)
├── contracts/                       # 33 tệp hợp đồng (5 Protobuf, 7 OpenAPI v1, 10 Event Schemas, Golden/Testdata)
├── deploy/                          # Compose overrides: polyglot-db, wave 2/3, postgres-consolidated, public (Caddy)
├── docs/
│   ├── architecture/                # Sơ đồ HTML/SVG Archify & báo cáo thiết kế microservices
│   ├── guides/                      # Hướng dẫn Frontend, OpenCode, MCP, Codebase Memory
│   └── reports/                     # Báo cáo Word, PDF, Slide HTML/PPTX & audit findings
├── scripts/
│   ├── e2e/                         # 35 kịch bản E2E (01–08, 10–35) & generate-staff-tokens.sh
│   ├── precommit-polyglot.sh        # Kiểm tra contracts, Go, .NET 9, Java trước commit
│   └── graphify-bootstrap.sh        # Dựng đồ thị tri thức Graphify offline
├── releases/                        # File APK build sẵn (senhong-bank-v0.1.apk)
├── gui-test-screenshots/            # Ảnh chụp kiểm thử giao diện các màn hình
├── docker-compose.yml               # Hạ tầng & dịch vụ lõi (mặc định kết hợp deploy/ qua run.sh)
└── run.sh                           # CLI điều khiển toàn bộ hệ thống (infra, be, fe, mobile, status, test)
```

---

## 🚀 6. Hướng Dẫn Cài Đặt & Khởi Chạy

### 6.1. Điều phối toàn hệ thống qua `./run.sh`
`run.sh` tự động ghép `docker-compose.yml` với các file polyglot trong `deploy/` (`polyglot-db`, `polyglot-3-services`, `polyglot-3-next`):

```bash
chmod +x run.sh ./mobile/run.sh

./run.sh infra      # Khởi động toàn bộ DBs (Postgres, CockroachDB, Mongo, MariaDB), Redis, RabbitMQ, Kafka, MinIO
./run.sh be         # Khởi động tất cả 20 backend microservices
./run.sh fe         # Khởi động Teller Portal React (:5173)
./run.sh all        # Khởi động đầy đủ Infra + Backend + Teller Portal
./run.sh status     # Kiểm tra health check của toàn bộ cổng dịch vụ & DB
./run.sh doctor     # Chẩn đoán môi trường Docker, Java, Flutter, ADB, cổng mạng
./run.sh tokens     # Cấp JWT token demo cho tài khoản cán bộ (teller1, teller2, manager1)
```

> Tùy chọn tiết kiệm RAM cho core Java DBs bằng `postgres-core` hợp nhất:
> ```bash
> docker compose -f docker-compose.yml -f deploy/docker-compose.polyglot-db.yml \
>   -f deploy/docker-compose.polyglot-3-services.yml -f deploy/docker-compose.polyglot-3-next.yml \
>   -f deploy/docker-compose.postgres-consolidated.yml up -d
> ```

### 6.2. Khởi chạy Mobile Flutter & Android Native
```bash
cd mobile
./run.sh deps       # Cài đặt dependencies (flutter pub get)
./run.sh analyze    # Phân tích tĩnh Flutter/Dart
./run.sh run        # Chạy trên thiết bị Android/Emulator (tự chạy adb reverse tcp:8080 tcp:8080)
./run.sh apk        # Đóng gói Android Release APK (R8/ProGuard)
./run.sh test       # Chạy unit & widget tests Flutter
```

Chạy kiểm thử riêng cho **eKYC SDK** (Dart & Android Native Kotlin):
```bash
cd packages/ekyc_sdk
flutter test
# Kiểm thử unit Kotlin (CameraX, CardScanner, JMRTD NFC):
cd ../.. && cd mobile/android && ./gradlew :ekyc_sdk:testDebugUnitTest
```

### 6.3. Kiểm thử Đa Ngôn Ngữ, Hợp Đồng & Chatbot RAG
```bash
bash scripts/precommit-polyglot.sh --all                 # Kiểm tra buf/contracts, Go, .NET 9, Java
python3 backend/services/chatbot-service/eval/run_eval.py  # Đánh giá truy hồi 153 câu golden
```

Thông tin tài khoản demo (cán bộ `teller1`, `teller2`, `manager1` và khách hàng ví `alice`, `bob`, `charlie`, `david`, `hoangmai`) xem tại [`ACCOUNTS.md`](ACCOUNTS.md).

---

## 🔒 7. Tiêu Chuẩn Bảo Mật & Kiểm Soát

- **Xác thực & Tài khoản:** Băm mật khẩu và PIN bằng `BCrypt` (`strength = 12`), khóa tài khoản sau 5 lần sai mật khẩu và khóa PIN sau 3 lần sai; JWT ký bởi `identity-service` và kiểm tra blacklist tức thời trên Redis tại `api-gateway`.
- **Gateway & Internal Trust:** Gateway gỡ header giả mạo từ client và ký `X-Internal-Key` / `X-Ekyc-Gateway-Key`; `chatbot-service` chỉ bind loopback `127.0.0.1:8000`; `ai-inference-service` chạy `read_only: true` trong mạng `ekyc-internal-net` không mở port ra host và giới hạn tải ảnh chỉ từ MinIO nội bộ chống SSRF.
- **eKYC Sinh trắc học & Anti-Injection:** Phiên hybrid crypto AES-256-GCM / RSA-OAEP-SHA256 (`TTL 900s` trên Redis), xác thực chứng thư **CSCA Passive Authentication** cho chip NFC CCCD, và **`CameraAttestationValidator`** đối chiếu metadata Camera2/AVFoundation cùng sensor timestamp chống giả mạo video/frame.
- **Chatbot AI Guardrails:** Chặn cứng yêu cầu xin OTP/PIN/lừa đảo, giới hạn tốc độ `SlidingWindowRateLimiter` (20 req/phút), token hóa và che PII (`tokenize_pii()` / `mask_pii()`).

---

## 🕸️ 8. Graphify & AI Agent Onboarding

Repo tích hợp **Graphify** — đồ thị tri thức AST Tree-sitter cục bộ (offline, 0 token: **`23.908` nodes · `57.562` edges · `778` communities** trên `1.761` files) cùng quy chuẩn điều hướng cho AI agent tại [`AGENTS.md`](AGENTS.md).

```bash
bash scripts/graphify-bootstrap.sh   # Dựng graph lần đầu (offline)
graphify query "luồng chuyển tiền P2P đi qua saga và ledger"
graphify explain "EkycSdkPlugin"
graphify update .                    # Cập nhật tăng dần sau khi sửa code
```

Chi tiết xem thêm tại [`docs/GRAPHIFY.md`](docs/GRAPHIFY.md) và [`contracts/README.md`](contracts/README.md).
