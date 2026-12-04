import { Pool, PoolClient } from 'pg';

const RETRYABLE_SQLSTATE = new Set(['40001', '40P01']);

const INIT_SQL = `
CREATE DATABASE IF NOT EXISTS ewallet_remittance_db;
CREATE TABLE IF NOT EXISTS ewallet_remittance_db.fx_rates (
    currency STRING PRIMARY KEY,
    country_name STRING NOT NULL,
    buy_rate_vnd DECIMAL(18, 4) NOT NULL,
    sell_rate_vnd DECIMAL(18, 4) NOT NULL,
    default_swift STRING NOT NULL,
    default_bank_name STRING NOT NULL,
    source STRING NOT NULL DEFAULT 'SBV_INTERBANK',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS ewallet_remittance_db.fx_quotes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id STRING NOT NULL,
    currency STRING NOT NULL REFERENCES ewallet_remittance_db.fx_rates(currency),
    foreign_amount DECIMAL(18, 2) NOT NULL CHECK (foreign_amount > 0),
    applied_rate_vnd DECIMAL(18, 4) NOT NULL CHECK (applied_rate_vnd > 0),
    vnd_amount DECIMAL(18, 0) NOT NULL CHECK (vnd_amount > 0),
    fee_vnd DECIMAL(18, 0) NOT NULL DEFAULT 120000,
    total_vnd DECIMAL(18, 0) NOT NULL CHECK (total_vnd > 0),
    status STRING NOT NULL DEFAULT 'ACTIVE',
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_fx_quotes_user_status ON ewallet_remittance_db.fx_quotes(user_id, status, expires_at);
CREATE TABLE IF NOT EXISTS ewallet_remittance_db.swift_transfers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    uetr UUID NOT NULL UNIQUE DEFAULT gen_random_uuid(),
    mt103_ref STRING NOT NULL UNIQUE,
    quote_id UUID UNIQUE REFERENCES ewallet_remittance_db.fx_quotes(id),
    user_id STRING NOT NULL,
    wallet_transaction_id STRING,
    currency STRING NOT NULL,
    foreign_amount DECIMAL(18, 2) NOT NULL CHECK (foreign_amount > 0),
    applied_rate_vnd DECIMAL(18, 4) NOT NULL,
    vnd_amount DECIMAL(18, 0) NOT NULL,
    fee_vnd DECIMAL(18, 0) NOT NULL DEFAULT 120000,
    total_vnd DECIMAL(18, 0) NOT NULL,
    beneficiary_name STRING NOT NULL,
    beneficiary_account STRING NOT NULL,
    swift_code STRING NOT NULL,
    bank_name STRING NOT NULL,
    country_code STRING NOT NULL,
    purpose STRING NOT NULL,
    aml_screening_status STRING NOT NULL DEFAULT 'CLEAR',
    status STRING NOT NULL DEFAULT 'DEBITED',
    failure_reason STRING,
    idempotency_key STRING NOT NULL UNIQUE,
    mt103_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_swift_transfers_user_created ON ewallet_remittance_db.swift_transfers(user_id, created_at DESC);
CREATE TABLE IF NOT EXISTS ewallet_remittance_db.swift_status_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    transfer_id UUID NOT NULL REFERENCES ewallet_remittance_db.swift_transfers(id) ON DELETE CASCADE,
    from_status STRING,
    to_status STRING NOT NULL,
    actor STRING NOT NULL,
    note STRING,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
INSERT INTO ewallet_remittance_db.fx_rates (currency, country_name, buy_rate_vnd, sell_rate_vnd, default_swift, default_bank_name)
VALUES
    ('USD', 'Hoa Kỳ (Mỹ)', 25150.0000, 25450.0000, 'CHASUS33', 'JPMorgan Chase Bank, N.A.'),
    ('JPY', 'Nhật Bản', 162.8000, 165.2000, 'BOTKJPJT', 'MUFG Bank, Ltd.'),
    ('KRW', 'Hàn Quốc', 18.1000, 18.5000, 'KOEXKRSE', 'KEB Hana Bank'),
    ('EUR', 'Châu Âu (EU)', 26850.0000, 27200.0000, 'BNPAFRPP', 'BNP Paribas'),
    ('GBP', 'Vương Quốc Anh', 31750.0000, 32150.0000, 'BARCGB22', 'Barclays Bank PLC'),
    ('SGD', 'Singapore', 18850.0000, 19120.0000, 'DBSSSGSG', 'DBS Bank Ltd'),
    ('AUD', 'Úc (Australia)', 16350.0000, 16650.0000, 'CTBAAU2S', 'Commonwealth Bank of Australia')
ON CONFLICT (currency) DO NOTHING;
`;

export function createCockroachPool(connectionString: string): Pool {
  return new Pool({
    connectionString,
    max: 10,
    idleTimeoutMillis: 15000,
    connectionTimeoutMillis: 5000,
  });
}

export async function ensureCockroachSchema(pool: Pool): Promise<void> {
  await pool.query(INIT_SQL);
}

/** Executes a CockroachDB SERIALIZABLE transaction with automatic 40001 retry backoff. */
export async function withSerializableRetry<T>(
  pool: Pool,
  fn: (client: PoolClient) => Promise<T>,
  maxAttempts: number = 4
): Promise<T> {
  let attempt = 0;
  while (true) {
    attempt += 1;
    const client = await pool.connect();
    try {
      await client.query('BEGIN ISOLATION LEVEL SERIALIZABLE');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err: unknown) {
      try {
        await client.query('ROLLBACK');
      } catch {
        // Ignore rollback failure on dead connection.
      }
      const code = (err as { code?: string })?.code;
      if (code && RETRYABLE_SQLSTATE.has(code) && attempt < maxAttempts) {
        await new Promise((r) => setTimeout(r, 25 * attempt));
        continue;
      }
      throw err;
    } finally {
      client.release();
    }
  }
}
