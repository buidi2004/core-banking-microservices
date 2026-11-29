# PHASE 2 — CHIA NGÔN NGỮ CHO 4 SERVICE MỚI

> **Trạng thái:** Đề xuất đã chốt — **Cách A**. Chưa viết code.
> **Ngày:** 30/11/2026
> **Phạm vi:** `card-service`, `risk-limit-service`, `reconciliation-service`, `lending-service`.
> **Bối cảnh:** Hệ thống hiện có 8 service (Java/Spring Boot, Python FastAPI), chưa có mã nguồn C# hoặc Rust.

---

## 1. Bảng chốt

| Service | Cách A (khuyến nghị — **đã chọn**) | Cách B (2 service Rust) |
| :--- | :--- | :--- |
| `card-service` | **Rust core + C# quản trị** | Rust |
| `risk-limit-service` | **Rust engine + C# rule/AML** | Rust |
| `reconciliation-service` | **C#** | C# |
| `lending-service` | **C#** | C# |

**Chốt theo Cách A:**

- **Rust** chỉ nằm ở 2 lõi hẹp: **authorization switch** của thẻ và **decision/scoring engine** của risk.
- **C#** sở hữu toàn bộ nghiệp vụ, quản trị, báo cáo, batch của cả 4 service.
- Không service nào viết 100% bằng Rust.
- Không đưa `reconciliation` và `lending` sang Rust.

---

## 2. Nguyên tắc chọn ngôn ngữ

| Tiêu chí | Chọn Rust | Chọn C# |
| :--- | :--- | :--- |
| Bản chất bài toán | CPU-bound, latency thấp, logic hẹp | CRUD, workflow, batch, báo cáo |
| Tần suất thay đổi | Ít đổi, ổn định | Thay đổi theo nghiệp vụ/sản phẩm |
| Yêu cầu bộ nhớ | An toàn bộ nhớ, không GC | Không cần kiểm soát thủ công |
| Hệ sinh thái | Byte-level, crypto, FFI, ISO 8583 | Web API, ORM, Excel/PDF, scheduler |
| Nhân sự | Có owner Rust dài hạn | Team Java chuyển sang 2–4 tuần |

**Hệ quả:** Rust là "lõi kỹ thuật" đặt sau gRPC; C# là "mặt tiền nghiệp vụ" và nơi business thay đổi.

---

## 3. Chi tiết từng service

### 3.1 `card-service` — Rust core + C# quản trị

**Phần Rust (core):**

- Authorization switch cho giao dịch thẻ.
- Parse **ISO 8583** (binary), mapping field, xử lý bitmap.
- **EMV** và **PIN block**.
- Tích hợp **HSM / PKCS#11**, mã hoá, ký, verify.
- Xử lý response code, timeout, retry ở mức switch.
- Mục tiêu: p99 thấp, không GC pause, container nhỏ.

**Phần C# (nghiệp vụ & quản trị):**

- Vòng đời thẻ: phát hành, kích hoạt, khoá/mở, thay thế, đóng.
- Quản lý hạn mức thẻ, cài đặt thẻ, kênh thanh toán.
- Sao kê thẻ, tra soát, khiếu nại/chargeback.
- Back-office cho vận hành và phê duyệt.
- Báo cáo thẻ.

**Ranh giới & hợp đồng:**

- Rust core ↔ C# qua **gRPC/Protobuf**, không share DB.
- C# sở hữu `ewallet_card_db`; Rust core **stateless** hoặc chỉ cache ngắn hạn.
- C# gọi Rust core cho mỗi authorization; Rust core không gọi ngược nghiệp vụ.
- Sự kiện: `banking.card.authorized.v1`, `banking.card.declined.v1`, `banking.card.status-changed.v1`.

**Vì sao không viết toàn bộ bằng Rust:**

- Domain thẻ rất rộng, thay đổi theo sản phẩm và quy định.
- Back-office/báo cáo dùng Rust sẽ chậm gấp nhiều lần.
- Chỉ phần switch mới thực sự cần Rust.

**Tiêu chí nghiệm thu:**

- 100% authorization đi qua Rust core, không bypass.
- p99 < 50ms (không tính mạng tới HSM/đối tác).
- Có test vector ISO 8583/EMV và soft-HSM trước khi lên HSM thật.
- Có cơ chế fallback rõ ràng khi Rust core lỗi.

---

### 3.2 `risk-limit-service` — Rust engine + C# rule/AML

**Phần Rust (engine):**

- Evaluate rule và trả quyết định `APPROVE / REVIEW / BLOCK`.
- Scoring gian lận, tính điểm rủi ro.
- Velocity counter, aggregation theo thời gian thực (Redis).
- Kiểm tra hạn mức ở chế độ read-only.
- Mục tiêu: p99 < 50ms, kết quả deterministic.

**Phần C# (quản trị & nghiệp vụ):**

- Quản lý hạn mức theo khách hàng/sản phẩm/kênh/ngày/tháng/cấp KYC.
- Quản lý rule dưới dạng **dữ liệu cấu hình** (JSON/YAML/DSL), có version và hot-reload.
- AML case management: hồ sơ, điều tra, trạng thái, báo cáo.
- Audit trail quyết định.
- API admin và tích hợp gateway.

**Ranh giới & hợp đồng:**

- Rule **không hard-code trong Rust**; Rust đọc rule đã publish từ C#.
- C# sở hữu `ewallet_risk_db`; Rust engine đọc rule qua cache/API nội bộ.
- Payment gọi C# API (hoặc Rust engine qua C#) trước `RESERVE_BALANCE`.
- Sự kiện: `banking.risk.decision.v1`, `banking.risk.limit-changed.v1`, `banking.risk.rule-published.v1`.

**Chính sách lỗi:**

- Hạn mức: **fail-closed** — không kiểm tra được thì chặn.
- Scoring rủi ro thấp: có thể fail-open **có cấu hình**, nhưng phải ghi audit.

**Vì sao không viết toàn bộ bằng Rust:**

- Rule và hạn mức thay đổi liên tục; dev Rust sẽ thành nút thắt.
- AML case là workflow/CRUD, C# nhanh và dễ bảo trì hơn.
- Rust chỉ cần cho phần tính toán và ra quyết định.

**Tiêu chí nghiệm thu:**

- 100% giao dịch đi qua kiểm tra, không có đường bypass.
- Rule thay đổi không cần build lại Rust.
- 100% quyết định có audit trail + trace ID.
- Chạy **shadow mode** tối thiểu 2 tuần trước khi chặn thật.

---

### 3.3 `reconciliation-service` — C#

**Phạm vi:**

- Nhận sao kê đối tác (NAPAS/VietQR/ngân hàng) dạng file hoặc API.
- Thu thập giao dịch nội bộ từ payment và ledger.
- Matching theo mã giao dịch, số tiền, thời gian, trạng thái.
- Phân loại break: thiếu một bên, lệch tiền, lệch trạng thái, trùng.
- Quản lý điều chỉnh và vòng đời break.
- Sinh báo cáo đối soát EOD phục vụ kiểm toán.

**Ranh giới & dữ liệu:**

- DB riêng: `ewallet_reconciliation_db`.
- Tiêu thụ `banking.payment.transaction-lifecycle.v1` (đã có).
- **Phụ thuộc cần chốt:** ledger-service hiện chỉ consume Kafka, chưa publish journal event. Chọn một trong hai:
  1. Thêm event `banking.ledger.journal-posted.v1` từ ledger (khuyến nghị), hoặc
  2. Gọi ledger query API để lấy bút toán.
- Sự kiện: `banking.reconciliation.run-completed.v1`, `banking.reconciliation.break-opened.v1`.
- Chỉ role admin/ops được gọi API.

**Vì sao C#:**

- Bài toán batch, đọc file, đối chiếu, báo cáo — không phải hot path.
- C# có hệ sinh thái tốt cho Excel/PDF/file format.
- Dev nhanh, dễ sửa khi đối tác đổi format.
- Rust không đem lại lợi ích đo được.

**Tiêu chí nghiệm thu:**

- 100% giao dịch trong ngày được đưa vào đối soát.
- Mọi break có phân loại, owner, SLA.
- Báo cáo EOD tái lập được (cùng input → cùng output).
- Có chế độ dry-run trước khi bật điều chỉnh thật.

---

### 3.4 `lending-service` — C#

**Phạm vi:**

- Sản phẩm vay, điều kiện, lãi suất, phí.
- Hồ sơ vay, thẩm định, phê duyệt/từ chối.
- Giải ngân qua ledger.
- Lịch trả nợ, kỳ hạn, dư nợ.
- Accrual lãi, phạt, phân loại nợ.
- Thu nợ, tất toán, cơ cấu lại.
- Báo cáo tín dụng.

**Ranh giới & dữ liệu:**

- DB riêng: `ewallet_lending_db`.
- Gọi ledger qua API/event để ghi nhận giải ngân và thu nợ.
- Sự kiện: `banking.loan.disbursed.v1`, `banking.loan.repayment-received.v1`, `banking.loan.delinquent.v1`.

**Vì sao C#:**

- Domain phức tạp, thay đổi theo sản phẩm và quy định.
- Cần `decimal` chính xác cho tiền và lãi.
- State machine và lịch trả nợ dễ viết, dễ test hơn nhiều so với Rust.
- Không có yêu cầu latency đặc biệt.

**Tiêu chí nghiệm thu:**

- Lịch trả nợ tái lập được và khớp ledger.
- Accrual lãi đúng theo ngày, không sai số.
- Phân loại nợ và báo cáo đúng quy định.
- Có kiểm thử với các kịch bản trả trước/trả muộn/tất toán.

---

## 4. Ranh giới & hợp đồng chung

| Hạng mục | Quy định |
| :--- | :--- |
| Giao tiếp đồng bộ | gRPC/Protobuf giữa Rust core và C#/Java |
| Giao tiếp bất đồng bộ | Kafka, tên topic có version `.v1` |
| Database | Database-per-service, không đọc chéo DB |
| Xác thực | JWT qua API Gateway; nội bộ dùng service token |
| Idempotency | Bắt buộc với mọi lệnh ghi tiền/trạng thái |
| Observability | OpenTelemetry, trace ID xuyên Java/C#/Rust |
| Hợp đồng | Contract test cho Protobuf và event schema |
| Cấu hình | Rule/hạn mức là dữ liệu, không hard-code |

---

## 5. Rủi ro & giảm thiểu

| Rủi ro | Mức | Giảm thiểu |
| :--- | :--- | :--- |
| Thiếu dev Rust | Cao | 1 senior owner; tối thiểu 2 người hiểu Rust |
| Rule thay đổi liên tục | Cao | Rule dạng dữ liệu, hot-reload, version hoá |
| Rust core làm chậm giao dịch | Trung bình | Benchmark, cache, timeout, fallback có kiểm soát |
| HSM/PKCS#11 FFI | Trung bình | Bọc lớp an toàn, test soft-HSM trước |
| Polyglot CI/CD | Trung bình | Template CI chung, Testcontainers, SBOM |
| Bus factor | Cao | Tài liệu hoá, pair review, không để 1 người |
| Lệch dữ liệu ledger ↔ reconciliation | Cao | Chốt sớm event/query API từ ledger |
| Trùng nguồn sự thật hạn mức | Trung bình | Di chuyển dần, payment chỉ đọc từ risk service |

---

## 6. Ước lượng

| Service | Cách A | Ghi chú |
| :--- | :--- | :--- |
| `risk-limit-service` | 8–10 tuần | Rust engine + C# admin |
| `reconciliation-service` | 8–10 tuần | C# |
| `card-service` | 10–13 tuần | Rust switch + C# lifecycle |
| `lending-service` | 10–12 tuần | C# |
| Ramp Rust | 1–3 tháng | Tuỳ kinh nghiệm team |

Với 3–4 người, dự kiến **4–5 tháng** cho cả 4 service, chưa tính tích hợp đối tác/HSM.

---

## 7. Lộ trình đề xuất

1. **Risk-limit trước** — bảo vệ toàn hệ thống, không phụ thuộc đối tác.
2. **Reconciliation** — đảm bảo toàn vẹn tiền, chốt sớm nguồn dữ liệu ledger.
3. **Card** — cần HSM/đối tác, khởi động song song phần C# lifecycle.
4. **Lending** — sau khi risk và ledger ổn định.

---

## 8. Việc cần chốt trước khi bắt đầu

- [ ] Ledger publish `journal-posted` event hay mở query API?
- [ ] Vendor HSM/PKCS#11 là gì, có SDK C/C++ không?
- [ ] Ai là owner Rust dài hạn?
- [ ] Rule/hạn mức dùng định dạng nào (JSON/YAML/DSL)?
- [ ] Có cần chạy shadow mode cho risk không, bao lâu?
- [ ] Đối tác đối soát (NAPAS/VietQR) cung cấp file hay API?

---

## 9. Kết luận

- **Cách A được chọn:** Rust cho 2 lõi hẹp, C# cho toàn bộ nghiệp vụ.
- **Rust:** `card-service` (authorization switch) và `risk-limit-service` (decision engine).
- **C#:** `reconciliation-service` và `lending-service`, đồng thời sở hữu phần quản trị của card/risk.
- **Không rewrite** Java core hiện có.
- **Không dùng C++** trừ khi có SDK native bắt buộc.
