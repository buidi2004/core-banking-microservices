# Contracts — Single Source of Truth (Polyglot Java / Go / C#)

Thư mục này chứa hợp đồng giao tiếp và bộ kiểm thử chuẩn dùng chung giữa các service Java hiện tại và 4 service mới (Go / C#).

## Cấu trúc

- `proto/` — Hợp đồng gRPC Protobuf (`buf.yaml` v2, lint `STANDARD`, breaking `FILE`).
- `openapi/` — Hợp đồng REST OpenAPI 3.0.3 (giữ tương thích 1-1 cho `/api/v1/cards/**` và `/api/v1/loans/**`, định nghĩa mới cho `/api/v1/risk/**` và `/api/v1/reconciliation/**`).
- `events/` — JSON Schema (Draft 2020-12) cho `KafkaEventEnvelope` và các topic `banking.<domain>.<event>.v1`.
- `testdata/` — Bộ test vector bất biến dùng chung cho cả Java, Go và C# (tính lãi, CIC 5 nhóm, risk rule, matching đối soát, ISO 8583).
- `golden/` — Characterization snapshots chụp hành vi thật từ `CardController` / `LoanController` (Java) làm chuẩn parity test.

## Quy ước gateway & tiền tệ

- Header gateway truyền xuống service: `X-User-Id`, `X-User-Name`, `X-User-Roles`, `X-User-Role`, `X-Branch-Id`, `X-Trace-Id`, `X-Idempotency-Key`, `X-Internal-Key`.
- Tiền VND là số nguyên đồng (`int64` ở Go/Proto, `decimal`/`long` ở C#, `BigDecimal` scale 0 ở Java), truyền dạng số nguyên/chuỗi chính xác, **cấm `float`/`double`**.

## Lệnh kiểm tra nhanh

```bash
cd contracts && buf lint
python3 contracts/scripts/validate_contracts.py
```
