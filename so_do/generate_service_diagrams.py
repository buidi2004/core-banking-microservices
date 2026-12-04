# -*- coding: utf-8 -*-
"""Sinh sơ đồ kiến trúc chi tiết cho từng service trong 21 microservices của Sen Hồng Bank."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, save, NAVY, GREEN, GRAY

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "services")
os.makedirs(OUT_DIR, exist_ok=True)

# Mỗi entry: (slug, title, subtitle, callers, modules, storages)
# callers: list of (label, sub, kind)
# modules: list of (label, sub) - 3 khối nội bộ
# storages: list of (label, sub, kind) - tối đa 3 khối hạ tầng/đích
SERVICES = [
    (
        "01_api_gateway",
        "api-gateway (:8080)",
        "Java 17/25 · Spring Cloud Gateway · 48 Routes",
        [("Mobile Flutter (75 màn)", "HTTPS / WSS", "proc"), ("Teller Portal (:5173)", "69 components", "proc")],
        [("JwtAuthenticationFilter", "Xác thực JWT · Blacklist"), ("Header Sanitizer", "Gỡ X-User-* · Tiêm Key"), ("Resilience4j CB", "CircuitBreaker · Fallback")],
        [("Redis (:6379)", "Token Blacklist", "data"), ("18 HTTP/WS Services", "Định tuyến :8081–:8099", "ext")],
    ),
    (
        "02_identity_service",
        "identity-service (:8081)",
        "Java 17/25 · Spring Boot 3.2.5 · Auth & KYC Profile",
        [("API Gateway (:8080)", "/api/v1/auth, /users, /staff", "proc"), ("ekyc-service (:8091)", "Cập nhật cấp KYC", "proc")],
        [("Auth & JWT Engine", "Access/Refresh · Lock 5 lần"), ("PIN & OTP Manager", "BCrypt-12 · Khóa PIN 3 lần"), ("User/Staff/Device", "Hồ sơ · Phản hồi pháp lý")],
        [("PostgreSQL (:5433)", "ewallet_identity_db", "data"), ("Redis (:6379)", "OTP · Session · Blacklist", "ext"), ("RabbitMQ / Kafka", "UserRegistered Event", "ext")],
    ),
    (
        "03_wallet_service",
        "wallet-service (:8082 / gRPC :9090)",
        "Java 17/25 · Spring Boot 3.2.5 · Balance & Lock",
        [("API Gateway (:8080)", "/api/v1/wallets/**", "proc"), ("payment-service (:8083)", "gRPC :9090 nội bộ", "proc")],
        [("WalletGrpcService", "Reserve / Debit / Credit"), ("Pessimistic Lock", "SELECT FOR UPDATE"), ("Limit & Balance", "Hạn mức ngày · Số dư")],
        [("PostgreSQL (:5434)", "ewallet_wallet_db", "data"), ("Kafka (:9092)", "balance-changed.v1", "ext"), ("RabbitMQ (:5672)", "UserRegistered Consumer", "ext")],
    ),
    (
        "04_payment_service",
        "payment-service (:8083)",
        "Java 17/25 · Spring Boot 3.2.5 · Saga & Outbox",
        [("API Gateway (:8080)", "/payments, /cash, /vietqr", "proc"), ("FX / Lending / Savings", "/internal/payments/polyglot", "proc")],
        [("PaymentSagaOrchestrator", "P2P · Auto-Reversal"), ("OutboxRelay (500ms)", "At-least-once Dual-Broker"), ("Maker-Checker & VietQR", "Nạp quầy · Hóa đơn · Lô")],
        [("PostgreSQL (:5435)", "ewallet_payment_db + Outbox", "data"), ("Wallet & Crypto gRPC", ":9090 · :9494 · Risk :9191", "ext"), ("Kafka + RabbitMQ", "transaction-lifecycle.v1", "ext")],
    ),
    (
        "05_ledger_service",
        "ledger-service (:8084)",
        "Java 17/25 · Spring Boot 3.2.5 · Double-Entry",
        [("RabbitMQ (:5672)", "wallet.transaction.events", "ext"), ("Kafka (:9092)", "payment & card events", "ext")],
        [("LedgerService", "JournalEntry POSTED bất biến"), ("Balance Validator", "DEBIT == CREDIT ( != 0 lỗi)"), ("AuditLogController", "Tra cứu & Đối soát sổ cái")],
        [("PostgreSQL (:5436)", "ewallet_ledger_db", "data"), ("Kafka (:9092)", "journal-posted.v1", "ext")],
    ),
    (
        "06_notification_service",
        "notification-service (:8085)",
        "Java 17/25 · Spring Boot 3.2.5 · Multi-Channel",
        [("Kafka & RabbitMQ", "journal-posted · transaction", "ext"), ("API Gateway (:8080)", "/notifications, /promotions", "proc")],
        [("WebSocketNotifier", "STOMP /topic/notifications"), ("FCM & SMS Formatter", "Push mobile · SMS Banking"), ("PromotionAdmin", "Banner CMS · Khuyến mãi")],
        [("PostgreSQL (:5437)", "ewallet_notification_db", "data"), ("Mobile / Teller WS", "Realtime Push & Toast", "ext")],
    ),
    (
        "07_ekyc_service",
        "ekyc-service (:8091)",
        "Java 17/25 · Spring Boot 3.2.5 · eKYC Orchestrator",
        [("API Gateway (:8080)", "/api/v1/ekyc/**, /kyc/**", "proc"), ("ekyc_sdk (Mobile)", "Hybrid AES-256 / RSA-OAEP", "proc")],
        [("Session & Crypto", "TTL 900s · Cooldown 429"), ("AiInferenceGrpcClient", "Gọi gRPC :50051 nội bộ"), ("KycWorkflowController", "Duyệt KYC · MinIO Presigned")],
        [("PostgreSQL (:5440)", "ewallet_ekyc_db · Audit", "data"), ("MinIO S3 (:9000)", "ekyc-documents bucket", "data"), ("Redis db 2 + Identity", "Nonce · Cập nhật KYC", "ext")],
    ),
    (
        "08_ai_inference_service",
        "ai-inference-service (gRPC :50051)",
        "Python 3.12 · FastAPI + ONNX Runtime CUDA (GTX 1650)",
        [("ekyc-service (:8091)", "gRPC :50051 (ekyc-internal-net)", "proc")],
        [("SCRFD-10G (det_10g)", "Phát hiện 5 điểm mốc mặt"), ("MiniFASNetV2 (PAD)", "Chống ảnh/video giả mạo"), ("ArcFace r50 + OCR", "Vector 512-d · Cosine >=0.42")],
        [("Stateless GPU/CPU", "read_only · Không lưu đĩa", "data"), ("Model Registry", "Warm load 1 worker", "ext")],
    ),
    (
        "09_ekyc_ai_service",
        "ekyc-ai-service (Legacy / Benchmark)",
        "Python 3.12 · FastAPI · Tiền thân trước khi tách lớp",
        [("Kịch bản Benchmark", "scripts/benchmark.py", "ext"), ("Regression Tests", "4 tệp pytest hồi quy", "ext")],
        [("face_pipeline.py", "SCRFD · MiniFAS · ArcFace"), ("image_quality.py", "Độ mờ · Ánh sáng · Góc mặt"), ("session_store & crypto", "Hybrid AES/RSA tiền thân")],
        [("Benchmark Metrics", "FAR / FRR (Wilson 95%)", "data"), ("Đã tách thành 2", "ekyc-svc + ai-inference", "ext")],
    ),
    (
        "10_chatbot_service",
        "chatbot-service (:8000)",
        "Python 3.11 · FastAPI · 7-Layer Dispatch & RAG",
        [("API Gateway (:8080)", "/api/v1/chat/** + X-Internal-Key", "proc")],
        [("Guardrails & JeV (<10ms)", "Chặn OTP/PIN · Phân loại nhanh"), ("AdvancedRAGEngine", "Hybrid RRF · CRAG-lite · ONNX"), ("ReAct & Polyglot Router", "Gọi Wallet/Card/FX/Savings")],
        [("pgvector (:5438)", "384-d HNSW · Semantic Cache", "data"), ("Gemini API (3-key)", "LLM ngoài + Extractive fallback", "ext"), ("Core & Polyglot APIs", "Truy vấn dữ liệu thật", "ext")],
    ),
    (
        "11_risk_limit_service",
        "risk-limit-service (:8086 / gRPC :9191)",
        "Go 1.26 · Chi v5.5 · Dynamic Rules & Velocity",
        [("API Gateway (:8080)", "/api/v1/risk/**", "proc"), ("Payment & Lending", "gRPC :9191 Risk Check", "proc")],
        [("Dynamic Rule Engine", "Rule JSON theo cấp KYC"), ("Velocity Counter", "Đếm tần suất theo cửa sổ"), ("Fraud Scoring", "Chấm điểm rủi ro giao dịch")],
        [("PostgreSQL (:5439)", "ewallet_risk_db", "data"), ("Redis (:6379)", "Rule Cache & Velocity", "ext")],
    ),
    (
        "12_card_service",
        "card-service (:8087 / gRPC :9292)",
        "Go 1.26 · Chi v5.5 · franz-go Kafka",
        [("API Gateway (:8080)", "/api/v1/cards/**", "proc")],
        [("Card Lifecycle", "Phát hành · Khóa/Mở · PIN"), ("Card Limit & Controls", "Hạn mức ngày · Thanh toán"), ("Switch gRPC Client", "Gọi card-auth-switch :9393")],
        [("PostgreSQL (:5439)", "ewallet_card_db", "data"), ("card-auth-switch", "gRPC :9393 (Rust)", "ext"), ("Kafka (:9092)", "card.* events -> Ledger", "ext")],
    ),
    (
        "13_card_auth_switch",
        "card-auth-switch (:8093 / gRPC :9393)",
        "Rust (Edition 2021) · Axum 0.7 + Tonic 0.12",
        [("card-service (:8087)", "gRPC :9393 Authorization", "proc")],
        [("ISO 8583 Parser", "Giải mã & đóng gói thông điệp"), ("Luhn & EMV Validator", "Kiểm tra số thẻ & PIN block"), ("Stateless Switch Core", "Zero GC pause · Độ trễ cực thấp")],
        [("Stateless Memory", "Không giữ trạng thái DB", "data"), ("testdata/vectors", "3 unit test #[test]", "ext")],
    ),
    (
        "14_reconciliation_service",
        "reconciliation-service (:8088)",
        "C# .NET 9 · ASP.NET Core + EF Core + Quartz",
        [("API Gateway (:8080)", "/api/v1/reconciliation/**", "proc"), ("Kafka (:9092)", "Sự kiện giao dịch & thẻ", "ext")],
        [("Quartz EOD Scheduler", "Chạy đối soát cuối ngày tự động"), ("NAPAS / VietQR Matcher", "Khớp lệnh 3 chiều"), ("Break Lifecycle", "Quản lý sai lệch · Dry-run")],
        [("PostgreSQL (:5439)", "ewallet_reconciliation_db", "data"), ("Kafka (:9092)", "Reconciliation Events", "ext")],
    ),
    (
        "15_lending_service",
        "lending-service (:8089)",
        "C# .NET 9 · ASP.NET Core + EF Core",
        [("API Gateway (:8080)", "/api/v1/loans/**", "proc")],
        [("Loan Origination", "Hồ sơ vay · Nhóm nợ CIC 1–5"), ("Repayment Schedule", "Lịch trả nợ gốc & lãi"), ("Disburse & Repay", "Giải ngân/Thu nợ qua Payment")],
        [("PostgreSQL (:5439)", "ewallet_lending_db", "data"), ("Risk & Payment", "gRPC :9191 · Payment :8083", "ext")],
    ),
    (
        "16_fx_remittance_service",
        "fx-remittance-service (:8094)",
        "Node.js · TypeScript + Fastify · CockroachDB SERIALIZABLE",
        [("API Gateway (:8080)", "/api/v1/fx/**, /remittance/**", "proc")],
        [("FX Rates & Quotes", "Báo giá & Khóa tỷ giá"), ("SWIFT Remittance", "Tạo lệnh · Settle / Reject"), ("AML & Payment Hook", "Sàng lọc AML · Debit/Refund")],
        [("CockroachDB (:26257)", "SERIALIZABLE Distributed TX", "data"), ("aml-compliance (:8095)", "/internal/v1/aml/screen", "ext"), ("payment-service (:8083)", "polyglot/debit & refund", "ext")],
    ),
    (
        "17_aml_compliance_service",
        "aml-compliance-service (:8095)",
        "Ruby · Sinatra + Puma · MongoDB 7",
        [("API Gateway (:8080)", "/api/v1/aml/** (Teller/Admin)", "proc"), ("fx-remittance (:8094)", "/internal/v1/aml/screen", "proc")],
        [("AML Screening Engine", "Đánh giá rủi ro giao dịch"), ("Case Management", "Tạo · Phân công · Quá hạn"), ("Event Audit Trail", "Nhật ký điều tra AML")],
        [("MongoDB (:27017)", "aml_compliance_db (Document)", "data"), ("Teller Portal (:5173)", "AmlCaseManagement UI", "ext")],
    ),
    (
        "18_lifestyle_vas_service",
        "lifestyle-vas-service (:8096)",
        "PHP 8.3 · Custom Router + PDO · MariaDB 11.4",
        [("API Gateway (:8080)", "/api/v1/lifestyle/**, /vas/**", "proc"), ("Partner Webhooks", "/lifestyle/webhooks/:provider", "ext")],
        [("Telco & Game Cards", "Nạp data · Mua thẻ game"), ("Flights & Insurance", "Vé máy bay · Bảo hiểm XH"), ("Order & Webhook", "Theo dõi đơn · Đối tác VAS")],
        [("MariaDB 11.4 (:3306)", "lifestyle_vas_db (InnoDB)", "data"), ("Mobile & Portal", "LifestyleVasManagement", "ext")],
    ),
    (
        "19_realtime_chat_presence",
        "realtime-chat-presence-service (:8097)",
        "Elixir 1.17 · Phoenix + Plug · WebSocket",
        [("API Gateway (:8080)", "/support, /live-chat, /ws-chat", "proc"), ("Chatbot / Internal", "/internal/v1/realtime/broadcast", "proc")],
        [("Presence Tracker", "Theo dõi online/offline BEAM"), ("Live Chat & Rooms", "Phòng chat · Handover từ AI"), ("Support Tickets", "Tạo · Gán nhân viên · Đóng")],
        [("Phoenix PubSub", "Phân phối tin nhắn realtime", "data"), ("Mobile & Support Desk", "WebSocket /socket", "ext")],
    ),
    (
        "20_crypto_signing_otp",
        "crypto-signing-otp-service (:8098 / gRPC :9494)",
        "Rust (Edition 2021) · Axum 0.7 · Ed25519 + TOTP/OCRA",
        [("API Gateway (:8080)", "/api/v1/crypto/**", "proc"), ("payment-service (:8083)", "CryptoVerificationClient", "proc")],
        [("Smart OTP Engine", "TOTP/OCRA · Activate · Sync"), ("PKI Ed25519 Sign/Verify", "Ký số & Xác minh chữ ký"), ("Signed PDF Receipt", "Xuất biên lai PDF có chữ ký")],
        [("PKI Key & Audit Logs", "Nhật ký ký số & OTP", "data"), ("Portal & Mobile", "PkiVerifyPanel · Smart OTP", "ext")],
    ),
    (
        "21_savings_wealth_service",
        "savings-wealth-service (:8099)",
        "Kotlin 1.9.25 · Spring Boot 3.3.5",
        [("API Gateway (:8080)", "/api/v1/savings/**", "proc")],
        [("Savings Products", "Danh mục kỳ hạn & lãi suất"), ("Account Lifecycle", "Mở sổ · Tất toán · Rút gốc"), ("Daily Accrual Job", "Tính lãi dự thu hằng ngày")],
        [("PostgreSQL (:5439)", "savings_db (Polyglot)", "data"), ("payment-service (:8083)", "Hạch toán mở/tất toán sổ", "ext")],
    ),
]


def draw_service(slug, title, subtitle, callers, modules, storages):
    W, H = 16.8, 10.6
    fig, ax = new_fig(W, H)

    # Header bar
    box(ax, 0.35, 9.25, 16.1, 1.05, (title, subtitle), "proc", fs=9.2)

    # Top: Callers (y = 6.95..8.55)
    zone(ax, 0.35, 6.75, 16.1, 2.15, "NGUỒN GỌI / CLIENT ĐẦU VÀO", GRAY)
    n_c = len(callers)
    cw = (15.3 - 0.5 * (n_c - 1)) / n_c
    cx0 = 0.75
    for idx, (lbl, sub, kind) in enumerate(callers):
        cx = cx0 + idx * (cw + 0.5)
        box(ax, cx, 7.00, cw, 1.35, (lbl, sub), kind, fs=8.0)
        arrow(ax, cx + cw / 2.0, 7.00, cx + cw / 2.0, 6.15, "", color=NAVY)

    # Middle: Core Modules (y = 3.55..6.15)
    zone(ax, 0.35, 3.55, 16.1, 2.60, f"KIẾN TRÚC NỘI BỘ — {title.split(' ')[0].upper()}", NAVY)
    mw = 4.85
    mx_list = [0.65, 5.975, 11.30]
    for mx, (mlbl, msub) in zip(mx_list, modules):
        box(ax, mx, 3.85, mw, 1.75, (mlbl, msub), "proc", fs=8.0)

    # Bottom: Storage & Downstream (y = 0.40..2.95)
    zone(ax, 0.35, 0.40, 16.1, 2.65, "CƠ SỞ DỮ LIỆU, BROKER & DỊCH VỤ ĐÍCH", GREEN)
    n_s = len(storages)
    sw = (15.3 - 0.5 * (n_s - 1)) / n_s
    sx0 = 0.75
    for idx, (slbl, ssub, kind) in enumerate(storages):
        sx = sx0 + idx * (sw + 0.5)
        box(ax, sx, 0.70, sw, 1.50, (slbl, ssub), kind, fs=8.0)
        arrow(ax, sx + sw / 2.0, 3.55, sx + sw / 2.0, 2.20, "", color=GREEN if kind == "data" else GRAY, ls="-" if kind == "data" else (0, (4, 3)))

    out_base = os.path.join(OUT_DIR, slug)
    save(fig, out_base)


def main():
    for entry in SERVICES:
        draw_service(*entry)
    print(f"Generated {len(SERVICES)} per-service diagrams in {OUT_DIR}")


if __name__ == "__main__":
    main()
