-- ============================================================================
-- POLYGLOT WAVE 3 (Elixir :8097, Rust :8098, Kotlin :8099)
-- Idempotent creation of 3 isolated PostgreSQL databases on postgres-polyglot (:5439)
-- ============================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'realtime_db_user') THEN
        CREATE USER realtime_db_user WITH PASSWORD 'RealtimeDb#Secure2026!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'crypto_db_user') THEN
        CREATE USER crypto_db_user WITH PASSWORD 'CryptoDb#Secure2026!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'savings_db_user') THEN
        CREATE USER savings_db_user WITH PASSWORD 'SavingsDb#Secure2026!';
    END IF;
END
$$;

SELECT 'CREATE DATABASE ewallet_realtime_db OWNER realtime_db_user ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'ewallet_realtime_db')\gexec

SELECT 'CREATE DATABASE ewallet_crypto_db OWNER crypto_db_user ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'ewallet_crypto_db')\gexec

SELECT 'CREATE DATABASE ewallet_savings_db OWNER savings_db_user ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'ewallet_savings_db')\gexec

REVOKE ALL ON DATABASE ewallet_realtime_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_crypto_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_savings_db FROM PUBLIC;

GRANT ALL PRIVILEGES ON DATABASE ewallet_realtime_db TO realtime_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_crypto_db TO crypto_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_savings_db TO savings_db_user;
