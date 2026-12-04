-- ============================================================================
-- Gộp 6 Database lõi vào 1 PostgreSQL container (Database-per-Service logic isolation)
-- Dùng kèm deploy/docker-compose.postgres-consolidated.yml khi muốn tiết kiệm thêm RAM.
-- ============================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'identity_db_user') THEN
        CREATE USER identity_db_user WITH PASSWORD 'IdentityDb#Secure2025!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'wallet_db_user') THEN
        CREATE USER wallet_db_user WITH PASSWORD 'WalletDb#Secure2025!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'payment_db_user') THEN
        CREATE USER payment_db_user WITH PASSWORD 'PaymentDb#Secure2025!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'ledger_app_user') THEN
        CREATE USER ledger_app_user WITH PASSWORD 'LedgerApp#Secure2025!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'notification_db_user') THEN
        CREATE USER notification_db_user WITH PASSWORD 'NotificationDb#Secure2025!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'ekyc_db_user') THEN
        CREATE USER ekyc_db_user WITH PASSWORD 'EkycDb#Secure2026!';
    END IF;
END
$$;

CREATE DATABASE ewallet_identity_db OWNER identity_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_wallet_db OWNER wallet_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_payment_db OWNER payment_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_ledger_db OWNER ledger_app_user ENCODING 'UTF8';
CREATE DATABASE ewallet_notification_db OWNER notification_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_ekyc_db OWNER ekyc_db_user ENCODING 'UTF8';

REVOKE ALL ON DATABASE ewallet_identity_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_wallet_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_payment_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_ledger_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_notification_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_ekyc_db FROM PUBLIC;

GRANT ALL PRIVILEGES ON DATABASE ewallet_identity_db TO identity_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_wallet_db TO wallet_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_payment_db TO payment_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_ledger_db TO ledger_app_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_notification_db TO notification_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_ekyc_db TO ekyc_db_user;
