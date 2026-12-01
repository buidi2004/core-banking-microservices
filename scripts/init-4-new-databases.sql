-- ============================================================================
-- GIAI DOAN T0: KHOI TAO 4 DATABASE CHO 4 SERVICE MOI (1 POSTGRES CONTAINER :5439)
-- Database-per-service logic isolation inside 1 shared local Postgres container
-- ============================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'risk_db_user') THEN
        CREATE USER risk_db_user WITH PASSWORD 'RiskDb#Secure2026!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'card_db_user') THEN
        CREATE USER card_db_user WITH PASSWORD 'CardDb#Secure2026!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'reconciliation_db_user') THEN
        CREATE USER reconciliation_db_user WITH PASSWORD 'ReconDb#Secure2026!';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'lending_db_user') THEN
        CREATE USER lending_db_user WITH PASSWORD 'LendingDb#Secure2026!';
    END IF;
END
$$;

CREATE DATABASE ewallet_risk_db OWNER risk_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_card_db OWNER card_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_reconciliation_db OWNER reconciliation_db_user ENCODING 'UTF8';
CREATE DATABASE ewallet_lending_db OWNER lending_db_user ENCODING 'UTF8';

REVOKE ALL ON DATABASE ewallet_risk_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_card_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_reconciliation_db FROM PUBLIC;
REVOKE ALL ON DATABASE ewallet_lending_db FROM PUBLIC;

GRANT ALL PRIVILEGES ON DATABASE ewallet_risk_db TO risk_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_card_db TO card_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_reconciliation_db TO reconciliation_db_user;
GRANT ALL PRIVILEGES ON DATABASE ewallet_lending_db TO lending_db_user;
