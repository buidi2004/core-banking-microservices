-- QĐ 2345/QĐ-NHNN: Lưu cấu hình xác thực khuôn mặt thanh toán theo từng người dùng
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS biometric_payment_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS biometric_threshold_amount BIGINT NOT NULL DEFAULT 10000000;
