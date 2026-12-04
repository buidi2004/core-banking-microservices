-- MariaDB 11.4 schema & seed data for lifestyle-vas-service (PHP, :8096)
CREATE DATABASE IF NOT EXISTS ewallet_lifestyle_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE ewallet_lifestyle_db;

CREATE TABLE IF NOT EXISTS vas_providers (
    id VARCHAR(36) PRIMARY KEY,
    code VARCHAR(40) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    category VARCHAR(40) NOT NULL,
    webhook_secret VARCHAR(128) NOT NULL,
    commission_bps INT NOT NULL DEFAULT 150,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS vas_products (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL,
    sku VARCHAR(64) NOT NULL UNIQUE,
    name VARCHAR(160) NOT NULL,
    category VARCHAR(40) NOT NULL,
    price_vnd DECIMAL(18, 0) NOT NULL,
    metadata_json JSON NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_vas_products_provider FOREIGN KEY (provider_id) REFERENCES vas_providers(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS vas_orders (
    id CHAR(36) PRIMARY KEY,
    order_code VARCHAR(40) NOT NULL UNIQUE,
    user_id VARCHAR(64) NOT NULL,
    provider_code VARCHAR(40) NOT NULL,
    product_sku VARCHAR(64) NOT NULL,
    category VARCHAR(40) NOT NULL,
    amount_vnd DECIMAL(18, 0) NOT NULL,
    commission_vnd DECIMAL(18, 0) NOT NULL DEFAULT 0,
    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    idempotency_key VARCHAR(128) NOT NULL UNIQUE,
    wallet_transaction_id VARCHAR(64) NULL,
    refund_transaction_id VARCHAR(64) NULL,
    provider_ref VARCHAR(80) NULL,
    customer_input_json JSON NOT NULL,
    fulfillment_payload JSON NULL,
    failure_reason VARCHAR(255) NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_vas_orders_user (user_id, created_at),
    INDEX idx_vas_orders_status (status, updated_at)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS vas_webhook_logs (
    id CHAR(36) PRIMARY KEY,
    provider_code VARCHAR(40) NOT NULL,
    event_id VARCHAR(100) NOT NULL UNIQUE,
    order_code VARCHAR(40) NOT NULL,
    signature_valid TINYINT(1) NOT NULL,
    raw_payload JSON NOT NULL,
    processed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_vas_webhook_order (order_code)
) ENGINE=InnoDB;

INSERT INTO vas_providers (id, code, name, category, webhook_secret, commission_bps, is_active)
VALUES
    ('prov-imedia', 'IMEDIA_FLIGHT', 'iMedia Air Ticketing Partner', 'FLIGHT', 'senhong-imedia-webhook-secret-2026', 250, 1),
    ('prov-vss', 'VN_SOCIAL_INSURANCE', 'Cổng Thu BHXH / BHYT Quốc gia', 'INSURANCE', 'senhong-bhxh-webhook-secret-2026', 50, 1),
    ('prov-telco', 'SEN_TELCO_HUB', 'Nhà mạng Viettel / Vina / Mobi / Wintel', 'TELCO', 'senhong-telco-webhook-secret-2026', 300, 1),
    ('prov-game', 'SEN_GAMECARD_HUB', 'Kho Thẻ Game & Giải trí Số', 'GAME_CARD', 'senhong-game-webhook-secret-2026', 400, 1)
ON DUPLICATE KEY UPDATE name = VALUES(name);

INSERT INTO vas_products (id, provider_id, sku, name, category, price_vnd, metadata_json, is_active)
VALUES
    ('prod-flt-vn1823', 'prov-imedia', 'VN-1823', 'Vietnam Airlines • TP.HCM → Phú Quốc (PQC)', 'FLIGHT', 890000, '{"airline":"Vietnam Airlines","route":"TP.HCM ➔ Phú Quốc (PQC)","depart":"07:15","discount":"-15%"}', 1),
    ('prod-flt-sq173', 'prov-imedia', 'SQ-173', 'Singapore Airlines • TP.HCM → Singapore (SIN)', 'FLIGHT', 2350000, '{"airline":"Singapore Airlines","route":"TP.HCM ➔ Singapore (SIN)","depart":"12:20","discount":"-10%"}', 1),
    ('prod-flt-vj512', 'prov-imedia', 'VJ-512', 'Vietjet Air • Hà Nội → Đà Nẵng (DAD)', 'FLIGHT', 690000, '{"airline":"Vietjet Air","route":"Hà Nội ➔ Đà Nẵng (DAD)","depart":"16:40","discount":"-20%"}', 1),
    ('prod-flt-nh898', 'prov-imedia', 'NH-898', 'All Nippon Airways • Hà Nội → Tokyo (NRT)', 'FLIGHT', 6800000, '{"airline":"All Nippon Airways (ANA)","route":"Hà Nội ➔ Tokyo (NRT)","depart":"23:30","discount":"-5%"}', 1),
    ('prod-data-st70k', 'prov-telco', 'ST70K', 'Gói Data ST70K - 15 GB / 30 Ngày', 'TELCO_DATA', 70000, '{"data":"15 GB","sub":"500 MB / ngày","duration":"30 Ngày","telco":"Viettel"}', 1),
    ('prod-data-st90n', 'prov-telco', 'ST90N', 'Gói Data ST90N - 120 GB / 30 Ngày', 'TELCO_DATA', 90000, '{"data":"120 GB","sub":"4 GB / ngày tốc độ cao","duration":"30 Ngày","telco":"Viettel"}', 1),
    ('prod-data-mxh100', 'prov-telco', 'MXH100', 'Gói Data MXH100 - 30 GB + Free Social', 'TELCO_DATA', 100000, '{"data":"30 GB","sub":"Free data Youtube, TikTok, FB","duration":"30 Ngày","telco":"Viettel"}', 1),
    ('prod-data-st15k', 'prov-telco', 'ST15K', 'Gói Data ST15K - 3 GB / 3 Ngày', 'TELCO_DATA', 15000, '{"data":"3 GB","sub":"Data dùng trong 3 ngày","duration":"3 Ngày","telco":"Viettel"}', 1),
    ('prod-data-12hd70', 'prov-telco', '12HD70', 'Gói Data 12HD70 - 60 GB / 12 Tháng', 'TELCO_DATA', 500000, '{"data":"60 GB","sub":"5GB/tháng x 12 tháng liên tục","duration":"12 Tháng","telco":"Mobifone"}', 1),
    ('prod-topup-100k', 'prov-telco', 'TOPUP-100K', 'Nạp tiền điện thoại 100.000đ', 'TELCO_TOPUP', 100000, '{"denomination":100000}', 1),
    ('prod-game-garena100', 'prov-game', 'GARENA-100K', 'Thẻ Garena 100.000đ', 'GAME_CARD', 100000, '{"publisher":"Garena","denomination":100000}', 1),
    ('prod-ins-bhxh', 'prov-vss', 'BHXH-TU-NGUYEN', 'Đóng BHXH Tự nguyện Quốc gia', 'INSURANCE', 0, '{"formula":"22% * income * months - subsidy"}', 1),
    ('prod-ins-bhyt', 'prov-vss', 'BHYT-HO-GIA-DINH', 'Gia hạn BHYT Hộ gia đình', 'INSURANCE', 81000, '{"monthlyFee":81000}', 1)
ON DUPLICATE KEY UPDATE name = VALUES(name), price_vnd = VALUES(price_vnd);
