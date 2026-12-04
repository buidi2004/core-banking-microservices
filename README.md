# 🚀 Sen Hồng Core Banking & E-Wallet Polyglot Microservices

[![Release APK](https://img.shields.io/badge/Release%20APK-v1.0.0--build.43-brightgreen.svg?logo=android&logoColor=white)](https://github.com/buidi2004/core-banking-microservices/releases/tag/v1.0.0-build.43)
[![CI/CD Pipeline](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions-blue.svg?logo=githubactions&logoColor=white)](https://github.com/buidi2004/core-banking-microservices/actions)
[![Polyglot](https://img.shields.io/badge/Microservices-21%20Services%20%7C%2010%20Languages-blueviolet.svg)](#-3-chi-tiết-21-microservices-backend-10-ngôn-ngữ)
[![Java 25](https://img.shields.io/badge/Java-17%20%2F%2025-orange.svg?logo=openjdk&logoColor=white)](https://www.oracle.com/java/)
[![Spring Boot 3](https://img.shields.io/badge/Spring%20Boot-3.2.5-brightgreen.svg?logo=springboot&logoColor=white)](https://spring.io/projects/spring-boot)
[![Flutter](https://img.shields.io/badge/Flutter-3.19%2B-blue.svg?logo=flutter&logoColor=white)](https://flutter.dev/)
[![Docker Compose](https://img.shields.io/badge/Docker%20Compose-36%20Containers-blue.svg?logo=docker&logoColor=white)](https://www.docker.com/)
[![Apache Kafka](https://img.shields.io/badge/Apache%20Kafka-KRaft-black.svg?logo=apachekafka&logoColor=white)](https://kafka.apache.org/)
[![RabbitMQ](https://img.shields.io/badge/RabbitMQ-3.12-orange.svg?logo=rabbitmq&logoColor=white)](https://www.rabbitmq.com/)

> [!TIP]
> 📱 **Tài nguyên & Báo cáo chính thức:**
> - **Ứng dụng Android:** [**`sen-hong-bank-v1.0.0.apk`**](https://github.com/buidi2004/core-banking-microservices/releases/tag/v1.0.0-build.43) (hoặc bản local `releases/senhong-bank-v0.1.apk`)
> - **Slide báo cáo 30 trang (HTML tương tác):** [`docs/reports/BAO_CAO_SLIDE_30_TRANG.html`](docs/reports/BAO_CAO_SLIDE_30_TRANG.html)
> - **Báo cáo PDF 30 trang:** [`docs/reports/Báo cáo Đồ án Sen Hồng Bank — 30 Trang (eKYC · NFC · Chatbot AI).pdf`](docs/reports/B%C3%A1o%20c%C3%A1o%20%C4%90%E1%BB%93%20%C3%A1n%20Sen%20H%E1%BB%93ng%20Bank%20%E2%80%94%2030%20Trang%20(eKYC%20%C2%B7%20NFC%20%C2%B7%20Chatbot%20AI).pdf)
> - **Báo cáo Word Nhóm 6:** [`docs/reports/BAO_CAO_NHOM_6_EKYC_NFC_CHATBOT_updated.docx`](docs/reports/BAO_CAO_NHOM_6_EKYC_NFC_CHATBOT_updated.docx)
> - **Sơ đồ kiến trúc tương tác:** [`docs/architecture/ewallet-system.html`](docs/architecture/ewallet-system.html)

---

## 📌 1. Giới Thiệu Tổng Quan

Hệ thống **Sen Hồng Core Banking & E-Wallet** là nền tảng tài chính số đa ngôn ngữ quy mô **21 microservices backend trên 10 ngôn ngữ lập trình**, **36 container Docker Compose**, **48 route API Gateway**, kết hợp cùng ứng dụng di động Flutter và cổng giao dịch viên React:

1. **Core Banking Java (7 dịch vụ):** `api-gateway` (`:8080`), 5 dịch vụ lõi (`identity`, `wallet` + gRPC `:9090`, `payment` Saga P2P & Outbox, `ledger` sổ cái kép, `notification` STOMP/FCM/SMS) và `ekyc-service` (`:8091`, tách khỏi AI inference).
2. **AI Sinh trắc eKYC & Chatbot RAG (Python GPU):**
   - `ai-inference-service` (gRPC `:50051`, cô lập mạng `ekyc-internal-net`, `read_only: true`): chạy 3 model ONNX trên GPU GTX 1650 (**SCRFD-10G**, **MiniFASNetV2** anti-spoofing, **ArcFace r50** vector 512 chiều) phục vụ QĐ 2345/QĐ-NHNN.
   - `chatbot-service` (`:8000`): Dispatch **7 tầng** (`Guardrails` → `Disambiguation` → `Long-Query 29 kịch bản` → `App Catalog & Guided Flow` → `JeV <10ms` → `ReAct 7 tools` → `AdvancedRAGEngine` `pgvector` Hybrid RRF + CRAG-lite + Semantic Cache 7 ngày + `gemini-3.5-flash-lite` kèm Extractive Fallback).
3. **Khối Polyglot mở rộng (11 dịch vụ trên 8 ngôn ngữ):** Go (`risk-limit`, `card`), Rust (`card-auth-switch`, `crypto-signing-otp`), C# .NET 9 (`reconciliation`, `lending`), Node.js/TypeScript (`fx-remittance` + CockroachDB), Ruby (`aml-compliance` + MongoDB), PHP 8.3 (`lifestyle-vas` + MariaDB), Elixir Phoenix (`realtime-chat-presence`), Kotlin (`savings-wealth`).
4. **Mobile Client (`mobile/`) & Plugin Native (`packages/ekyc_sdk/`):** Flutter Clean Architecture (**75 màn hình/modal**), Liquid Glass UI, đọc chip NFC CCCD chuẩn ICAO 9303 (BAC/PACE + CSCA Passive Authentication) trên Android (CameraX + JMRTD) & iOS (AVFoundation + CoreNFC).
5. **Teller Portal (`frontend/cash-deposit-portal/`, `:5173`):** React 18 + TypeScript + Vite (**69 components**) phục vụ duyệt nạp quầy Maker-Checker 2 cấp, đối soát EOD, quản trị thẻ, khoản vay, AML và Chatbot.

---

## 🏛️ 2. Kiến Trúc Kỹ Thuật Cốt Lõi

- **Database-per-Service & Polyglot Persistence:** Tuyệt đối không JOIN chéo DB; sử dụng 7 engine lưu trữ phù hợp từng miền (`PostgreSQL`, `pgvector`, `CockroachDB SERIALIZABLE`, `MongoDB`, `MariaDB`, `Redis 7`, `MinIO S3`).
- **Giao tiếp lai đồng bộ – bất đồng bộ:** REST/JSON qua API Gateway (`:8080`), gRPC/Protobuf cho điểm nóng nội bộ (`:9090`, `:50051`, `:9191`, `:9292`, `:9393`, `:9494`), và **Transactional Outbox Dual-Broker** đẩy song song **RabbitMQ** (task queue/DLQ) + **Kafka KRaft** (event stream).
- **Saga Orchestration & Sổ cái kép:** `PaymentSagaOrchestrator` điều phối `RESERVE_BALANCE` → `DEBIT_WALLET` → `CREDIT_WALLET` kèm **Auto-Reversal** hoàn tiền tự động; `ledger-service` đảm bảo $\sum \text{Debit} = \sum \text{Credit}$ ($\Delta = 0\text{ VND}$); `wallet-service` khóa bi quan `SELECT ... FOR UPDATE`.
- **Contract-First (`contracts/`):** 29 tệp hợp đồng (5 Protobuf, 7 OpenAPI v1, 10 Event Schemas, Golden Vectors) kiểm tra qua `buf` & `validate_contracts.py`.

---

## ⚙️ 3. Chi Tiết 21 Microservices Backend (10 Ngôn Ngữ)

| Nhóm / Ngôn ngữ | Dịch vụ | Cổng HTTP | gRPC / Nội bộ | CSDL / Hạ tầng |
| :--- | :--- | :---: | :---: | :--- |
| **Java 17/25** | `api-gateway` | `8080` | — | Redis `:6379` (JWT Blacklist, 48 routes) |
| **Java 17/25** | `identity-service` | `8081` | — | `ewallet_identity_db` (`:5433`) |
| **Java 17/25** | `wallet-service` | `8082` | `9090` | `ewallet_wallet_db` (`:5434`, Pessimistic Lock) |
| **Java 17/25** | `payment-service` | `8083` | — | `ewallet_payment_db` (`:5435`, Saga & Outbox) |
| **Java 17/25** | `ledger-service` | `8084` | — | `ewallet_ledger_db` (`:5436`, Double-Entry) |
| **Java 17/25** | `notification-service` | `8085` | — | `ewallet_notification_db` (`:5437`, STOMP/FCM) |
| **Java 17/25** | `ekyc-service` | `8091` | — | `ewallet_ekyc_db` (`:5440`), MinIO `:9000`, Redis |
| **Python FastAPI** | `ai-inference-service` | `8900` (nội bộ) | `50051` | Stateless ONNX GPU (`ekyc-internal-net`) |
| **Python FastAPI** | `chatbot-service` | `8000` (127.0.0.1) | — | `ewallet_chatbot_db` (`:5438`, `pgvector`) |
| **Python FastAPI** | `ekyc-ai-service` (tiền thân) | — | — | Bộ benchmark & tham chiếu pipeline |
| **Go 1.26** | `risk-limit-service` | `8086` | `9191` | Postgres Polyglot (`:5439`) + Redis |
| **Go 1.26** | `card-service` | `8087` | `9292` | Postgres Polyglot (`:5439`) |
| **C# .NET 9** | `reconciliation-service` | `8088` | — | Postgres Polyglot (`:5439`) + Quartz EOD |
| **C# .NET 9** | `lending-service` | `8089` | — | Postgres Polyglot (`:5439`) + Kafka |
| **Rust** | `card-auth-switch` | `8093` | `9393` | Stateless (ISO 8583, Luhn, EMV, PIN block) |
| **Rust** | `crypto-signing-otp-service` | `8098` | `9494` | Stateless / PKI Ed25519 & Smart OTP |
| **Node.js / TS** | `fx-remittance-service` | `8094` | — | CockroachDB (`:26257`, `SERIALIZABLE`) |
| **Ruby** | `aml-compliance-service` | `8095` | — | MongoDB (`:27017`) |
| **PHP 8.3** | `lifestyle-vas-service` | `8096` | — | MariaDB 11.4 (`:3306`) |
| **Elixir Phoenix** | `realtime-chat-presence-service` | `8097` | — | WebSocket `/ws-chat` (Phoenix PubSub) |
| **Kotlin Spring** | `savings-wealth-service` | `8099` | — | Postgres Polyglot (`:5439`) |

---

## 📁 4. Cấu Trúc Thư Mục Dự Án

```text
core-banking-microservices/
├── backend/
│   ├── common-library/              # Protobuf stubs, shared DTOs, event envelopes
│   └── services/                    # 21 microservices trên 10 ngôn ngữ
├── mobile/                          # Ứng dụng Flutter Sen Hồng Bank (75 màn hình/modal)
├── packages/ekyc_sdk/               # Plugin Flutter + Native Kotlin (Android) & Swift (iOS)
├── frontend/cash-deposit-portal/    # Teller Portal React 18 + TypeScript + Vite (69 components)
├── contracts/                       # 29 tệp hợp đồng (Protobuf, OpenAPI, Event Schemas, Golden)
├── deploy/                          # Các file Docker Compose mở rộng Polyglot & DB
├── docs/
│   ├── architecture/                # Sơ đồ HTML/SVG & báo cáo thiết kế hệ thống
│   ├── guides/                      # Hướng dẫn OpenCode, Frontend, MCP, Memory
│   └── reports/                     # Báo cáo Word, PDF, Slide 30 trang HTML & bug findings
├── scripts/
│   ├── e2e/                         # 34 kịch bản E2E (01–08 & 10–35)
│   └── precommit-polyglot.sh        # Kiểm tra hợp đồng & đa ngôn ngữ trước commit
├── so_do/                           # Mã nguồn Python sinh sơ đồ kiến trúc
├── gui-test-screenshots/            # Ảnh chụp kiểm thử giao diện 77 màn hình & misc/
├── docker-compose.yml               # Cụm hạ tầng lõi (21 services)
└── run.sh                           # CLI điều khiển toàn bộ hệ thống
```

---

## 🚀 5. Hướng Dẫn Cài Đặt & Khởi Chạy

### Khởi động nhanh toàn hệ thống
```bash
chmod +x run.sh ./mobile/run.sh

./run.sh all        # Khởi động Infra + Microservices + Teller Portal
./run.sh infra      # Postgres DBs, Redis, RabbitMQ, Kafka
./run.sh be         # Các dịch vụ Backend
./run.sh fe         # Cổng giao dịch viên React (:5173)
./run.sh health     # Kiểm tra sức khỏe toàn bộ cổng dịch vụ
```

### Khởi chạy Mobile Flutter
```bash
cd mobile
./run.sh deps       # Cài đặt dependencies
./run.sh analyze    # Kiểm tra phân tích tĩnh
./run.sh run        # Chạy trên Emulator/Thiết bị (tự cấu hình adb reverse :8080)
./run.sh test       # Chạy bộ kiểm thử Flutter
```

### Kiểm thử đa ngôn ngữ & E2E
```bash
bash scripts/precommit-polyglot.sh                      # Kiểm tra contracts, Go, .NET 9, Java
python3 backend/services/chatbot-service/eval/run_eval.py  # Đo truy hồi 153 câu golden
```

---

## 🔒 6. Tiêu Chuẩn Bảo Mật & Kiểm Soát

- **Mật khẩu & PIN:** Băm `BCrypt` (`strength = 12`), khóa đăng nhập sau 5 lần sai, khóa PIN sau 3 lần sai.
- **API Gateway (`:8080`):** Xác thực JWT + Redis Token Blacklist, gỡ header `X-User-*` và `X-Ekyc-Gateway-Key` giả mạo từ client.
- **eKYC & NFC:** Phiên hybrid crypto AES-256-GCM / RSA-OAEP-SHA256 (`TTL 900s` trên Redis db 2), cô lập `ai-inference-service` trên mạng nội bộ, cooldown 1–30s (`HTTP 429`).
- **Chatbot AI:** `Guardrails` chặn cứng xin OTP/PIN/lừa đảo, `SlidingWindowRateLimiter` (20 req/phút), `tokenize_pii()` / `mask_pii()`.

---

## 🕸️ 7. Graphify & AI Onboarding

Repo tích hợp **Graphify** (đồ thị tri thức AST cục bộ, offline, 0 token: `7.801` nodes · `17.525` edges · `315` communities) cùng điểm vào chung cho mọi AI agent tại [`AGENTS.md`](AGENTS.md).

```bash
bash scripts/graphify-bootstrap.sh   # Dựng graph lần đầu (offline)
graphify query "luồng chuyển tiền P2P đi qua saga và ledger"
graphify explain "PaymentSagaOrchestrator"
graphify update .                    # Cập nhật tăng dần sau khi sửa code
```

Chi tiết xem thêm tại [`docs/GRAPHIFY.md`](docs/GRAPHIFY.md) và [`ACCOUNTS.md`](ACCOUNTS.md).
