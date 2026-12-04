use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::future::Future;
use std::pin::Pin;
use std::sync::Arc;
use tokio::sync::Mutex;

pub type BoxFuture<'a, T> = Pin<Box<dyn Future<Output = T> + Send + 'a>>;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct EnrollmentRecord {
    pub user_id: String,
    pub device_id: String,
    pub device_name: String,
    pub signer_name: String,
    pub pin_salt: String,
    pub pin_hash: String,
    pub encrypted_totp_secret: String,
    pub encrypted_ed25519_secret: String,
    pub public_key_base64: String,
    pub certificate_serial: String,
    pub ca_provider: String,
    pub valid_from: String,
    pub valid_until: String,
    pub smart_otp_enabled: bool,
    pub biometric_binding: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SigningLogRecord {
    pub id: String,
    pub user_id: String,
    pub entity_type: String,
    pub entity_id: String,
    pub title: String,
    pub payload_sha256: String,
    pub signature_base64: String,
    pub public_key_base64: String,
    pub certificate_serial: String,
    pub amount_vnd: i64,
    pub algorithm: String,
    pub status: String,
    pub signed_at: DateTime<Utc>,
}

pub trait CryptoStore: Send + Sync {
    fn get_enrollment<'a>(&'a self, user_id: &'a str) -> BoxFuture<'a, Result<Option<EnrollmentRecord>, String>>;
    fn upsert_enrollment<'a>(&'a self, record: EnrollmentRecord) -> BoxFuture<'a, Result<EnrollmentRecord, String>>;
    fn append_signing_log<'a>(&'a self, log: SigningLogRecord) -> BoxFuture<'a, Result<SigningLogRecord, String>>;
    fn list_signing_logs<'a>(&'a self, user_id: &'a str, limit: i64) -> BoxFuture<'a, Result<Vec<SigningLogRecord>, String>>;
    fn find_log_by_entity<'a>(&'a self, user_id: &'a str, entity_id: &'a str) -> BoxFuture<'a, Result<Option<SigningLogRecord>, String>>;
}

pub trait ReplayGuard: Send + Sync {
    fn check_and_mark<'a>(&'a self, key: &'a str, ttl_seconds: u64) -> BoxFuture<'a, Result<bool, String>>;
}

#[derive(Default)]
pub struct InMemoryCryptoStore {
    enrollments: Mutex<HashMap<String, EnrollmentRecord>>,
    logs: Mutex<Vec<SigningLogRecord>>,
}

impl CryptoStore for InMemoryCryptoStore {
    fn get_enrollment<'a>(&'a self, user_id: &'a str) -> BoxFuture<'a, Result<Option<EnrollmentRecord>, String>> {
        Box::pin(async move { Ok(self.enrollments.lock().await.get(user_id).cloned()) })
    }

    fn upsert_enrollment<'a>(&'a self, record: EnrollmentRecord) -> BoxFuture<'a, Result<EnrollmentRecord, String>> {
        Box::pin(async move {
            self.enrollments
                .lock()
                .await
                .insert(record.user_id.clone(), record.clone());
            Ok(record)
        })
    }

    fn append_signing_log<'a>(&'a self, log: SigningLogRecord) -> BoxFuture<'a, Result<SigningLogRecord, String>> {
        Box::pin(async move {
            self.logs.lock().await.push(log.clone());
            Ok(log)
        })
    }

    fn list_signing_logs<'a>(&'a self, user_id: &'a str, limit: i64) -> BoxFuture<'a, Result<Vec<SigningLogRecord>, String>> {
        Box::pin(async move {
            let guard = self.logs.lock().await;
            let mut items: Vec<_> = guard
                .iter()
                .filter(|l| l.user_id == user_id)
                .cloned()
                .collect();
            items.sort_by(|a, b| b.signed_at.cmp(&a.signed_at));
            items.truncate(limit.max(1) as usize);
            Ok(items)
        })
    }

    fn find_log_by_entity<'a>(&'a self, user_id: &'a str, entity_id: &'a str) -> BoxFuture<'a, Result<Option<SigningLogRecord>, String>> {
        Box::pin(async move {
            let guard = self.logs.lock().await;
            Ok(guard
                .iter()
                .rev()
                .find(|l| l.user_id == user_id && l.entity_id == entity_id)
                .cloned())
        })
    }
}

#[derive(Default)]
pub struct InMemoryReplayGuard {
    used: Mutex<HashMap<String, i64>>,
}

impl ReplayGuard for InMemoryReplayGuard {
    fn check_and_mark<'a>(&'a self, key: &'a str, ttl_seconds: u64) -> BoxFuture<'a, Result<bool, String>> {
        Box::pin(async move {
            let now = Utc::now().timestamp();
            let mut guard = self.used.lock().await;
            guard.retain(|_, exp| *exp > now);
            if guard.contains_key(key) {
                return Ok(false);
            }
            guard.insert(key.to_string(), now + ttl_seconds as i64);
            Ok(true)
        })
    }
}

pub struct PostgresCryptoStore {
    database_url: String,
    client: Arc<Mutex<Option<tokio_postgres::Client>>>,
}

impl PostgresCryptoStore {
    pub async fn connect(database_url: &str) -> Result<Self, String> {
        let store = Self {
            database_url: database_url.to_string(),
            client: Arc::new(Mutex::new(None)),
        };
        store.ensure_schema().await?;
        Ok(store)
    }

    async fn get_client<'a>(
        database_url: &str,
        guard: &'a mut Option<tokio_postgres::Client>,
    ) -> Result<&'a tokio_postgres::Client, String> {
        let needs_reconnect = match guard.as_ref() {
            Some(c) => c.is_closed(),
            None => true,
        };
        if needs_reconnect {
            let (client, connection) = tokio_postgres::connect(database_url, tokio_postgres::NoTls)
                .await
                .map_err(|e| format!("Postgres connect error: {e}"))?;
            tokio::spawn(async move {
                if let Err(e) = connection.await {
                    tracing::error!("Postgres connection error: {}", e);
                }
            });
            *guard = Some(client);
        }
        Ok(guard.as_ref().expect("initialized postgres client"))
    }

    async fn ensure_schema(&self) -> Result<(), String> {
        let mut guard = self.client.lock().await;
        let client = Self::get_client(&self.database_url, &mut guard).await?;
        client
            .batch_execute(
                r#"
                CREATE TABLE IF NOT EXISTS smart_otp_enrollments (
                    user_id VARCHAR(64) PRIMARY KEY,
                    device_id VARCHAR(128) NOT NULL,
                    device_name VARCHAR(160) NOT NULL,
                    signer_name VARCHAR(160) NOT NULL,
                    pin_salt VARCHAR(64) NOT NULL,
                    pin_hash VARCHAR(128) NOT NULL,
                    encrypted_totp_secret TEXT NOT NULL,
                    encrypted_ed25519_secret TEXT NOT NULL,
                    public_key_base64 TEXT NOT NULL,
                    certificate_serial VARCHAR(64) NOT NULL,
                    ca_provider VARCHAR(120) NOT NULL,
                    valid_from VARCHAR(32) NOT NULL,
                    valid_until VARCHAR(32) NOT NULL,
                    smart_otp_enabled BOOLEAN NOT NULL DEFAULT TRUE,
                    biometric_binding BOOLEAN NOT NULL DEFAULT TRUE,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                );

                CREATE TABLE IF NOT EXISTS signing_logs (
                    id VARCHAR(64) PRIMARY KEY,
                    user_id VARCHAR(64) NOT NULL,
                    entity_type VARCHAR(48) NOT NULL,
                    entity_id VARCHAR(128) NOT NULL,
                    title VARCHAR(255) NOT NULL,
                    payload_sha256 VARCHAR(128) NOT NULL,
                    signature_base64 TEXT NOT NULL,
                    public_key_base64 TEXT NOT NULL,
                    certificate_serial VARCHAR(64) NOT NULL,
                    amount_vnd BIGINT NOT NULL DEFAULT 0,
                    algorithm VARCHAR(64) NOT NULL,
                    status VARCHAR(32) NOT NULL,
                    signed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                );

                CREATE INDEX IF NOT EXISTS idx_signing_logs_user
                    ON signing_logs(user_id, signed_at DESC);
                "#,
            )
            .await
            .map_err(|e| format!("Schema init error: {e}"))?;
        Ok(())
    }
}

impl CryptoStore for PostgresCryptoStore {
    fn get_enrollment<'a>(&'a self, user_id: &'a str) -> BoxFuture<'a, Result<Option<EnrollmentRecord>, String>> {
        Box::pin(async move {
            let mut guard = self.client.lock().await;
            let client = Self::get_client(&self.database_url, &mut guard).await?;
            let row = client
                .query_opt(
                    "SELECT user_id, device_id, device_name, signer_name, pin_salt, pin_hash, encrypted_totp_secret, encrypted_ed25519_secret, public_key_base64, certificate_serial, ca_provider, valid_from, valid_until, smart_otp_enabled, biometric_binding, created_at, updated_at FROM smart_otp_enrollments WHERE user_id = $1",
                    &[&user_id],
                )
                .await
                .map_err(|e| format!("Query enrollment error: {e}"))?;
            Ok(row.map(|r| EnrollmentRecord {
                user_id: r.get(0),
                device_id: r.get(1),
                device_name: r.get(2),
                signer_name: r.get(3),
                pin_salt: r.get(4),
                pin_hash: r.get(5),
                encrypted_totp_secret: r.get(6),
                encrypted_ed25519_secret: r.get(7),
                public_key_base64: r.get(8),
                certificate_serial: r.get(9),
                ca_provider: r.get(10),
                valid_from: r.get(11),
                valid_until: r.get(12),
                smart_otp_enabled: r.get(13),
                biometric_binding: r.get(14),
                created_at: r.get(15),
                updated_at: r.get(16),
            }))
        })
    }

    fn upsert_enrollment<'a>(&'a self, rec: EnrollmentRecord) -> BoxFuture<'a, Result<EnrollmentRecord, String>> {
        Box::pin(async move {
            let mut guard = self.client.lock().await;
            let client = Self::get_client(&self.database_url, &mut guard).await?;
            client
                .execute(
                    r#"
                    INSERT INTO smart_otp_enrollments (
                        user_id, device_id, device_name, signer_name, pin_salt, pin_hash,
                        encrypted_totp_secret, encrypted_ed25519_secret, public_key_base64,
                        certificate_serial, ca_provider, valid_from, valid_until,
                        smart_otp_enabled, biometric_binding, created_at, updated_at
                    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17)
                    ON CONFLICT (user_id) DO UPDATE SET
                        device_id = EXCLUDED.device_id,
                        device_name = EXCLUDED.device_name,
                        signer_name = EXCLUDED.signer_name,
                        pin_salt = EXCLUDED.pin_salt,
                        pin_hash = EXCLUDED.pin_hash,
                        encrypted_totp_secret = EXCLUDED.encrypted_totp_secret,
                        encrypted_ed25519_secret = EXCLUDED.encrypted_ed25519_secret,
                        public_key_base64 = EXCLUDED.public_key_base64,
                        certificate_serial = EXCLUDED.certificate_serial,
                        smart_otp_enabled = EXCLUDED.smart_otp_enabled,
                        biometric_binding = EXCLUDED.biometric_binding,
                        updated_at = EXCLUDED.updated_at
                    "#,
                    &[
                        &rec.user_id,
                        &rec.device_id,
                        &rec.device_name,
                        &rec.signer_name,
                        &rec.pin_salt,
                        &rec.pin_hash,
                        &rec.encrypted_totp_secret,
                        &rec.encrypted_ed25519_secret,
                        &rec.public_key_base64,
                        &rec.certificate_serial,
                        &rec.ca_provider,
                        &rec.valid_from,
                        &rec.valid_until,
                        &rec.smart_otp_enabled,
                        &rec.biometric_binding,
                        &rec.created_at,
                        &rec.updated_at,
                    ],
                )
                .await
                .map_err(|e| format!("Upsert enrollment error: {e}"))?;
            Ok(rec)
        })
    }

    fn append_signing_log<'a>(&'a self, log: SigningLogRecord) -> BoxFuture<'a, Result<SigningLogRecord, String>> {
        Box::pin(async move {
            let mut guard = self.client.lock().await;
            let client = Self::get_client(&self.database_url, &mut guard).await?;
            client
                .execute(
                    r#"
                    INSERT INTO signing_logs (
                        id, user_id, entity_type, entity_id, title, payload_sha256,
                        signature_base64, public_key_base64, certificate_serial,
                        amount_vnd, algorithm, status, signed_at
                    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)
                    "#,
                    &[
                        &log.id,
                        &log.user_id,
                        &log.entity_type,
                        &log.entity_id,
                        &log.title,
                        &log.payload_sha256,
                        &log.signature_base64,
                        &log.public_key_base64,
                        &log.certificate_serial,
                        &log.amount_vnd,
                        &log.algorithm,
                        &log.status,
                        &log.signed_at,
                    ],
                )
                .await
                .map_err(|e| format!("Insert signing log error: {e}"))?;
            Ok(log)
        })
    }

    fn list_signing_logs<'a>(&'a self, user_id: &'a str, limit: i64) -> BoxFuture<'a, Result<Vec<SigningLogRecord>, String>> {
        Box::pin(async move {
            let mut guard = self.client.lock().await;
            let client = Self::get_client(&self.database_url, &mut guard).await?;
            let rows = client
                .query(
                    "SELECT id, user_id, entity_type, entity_id, title, payload_sha256, signature_base64, public_key_base64, certificate_serial, amount_vnd, algorithm, status, signed_at FROM signing_logs WHERE user_id = $1 ORDER BY signed_at DESC LIMIT $2",
                    &[&user_id, &limit.max(1)],
                )
                .await
                .map_err(|e| format!("Query signing logs error: {e}"))?;
            Ok(rows
                .into_iter()
                .map(|r| SigningLogRecord {
                    id: r.get(0),
                    user_id: r.get(1),
                    entity_type: r.get(2),
                    entity_id: r.get(3),
                    title: r.get(4),
                    payload_sha256: r.get(5),
                    signature_base64: r.get(6),
                    public_key_base64: r.get(7),
                    certificate_serial: r.get(8),
                    amount_vnd: r.get(9),
                    algorithm: r.get(10),
                    status: r.get(11),
                    signed_at: r.get(12),
                })
                .collect())
        })
    }

    fn find_log_by_entity<'a>(&'a self, user_id: &'a str, entity_id: &'a str) -> BoxFuture<'a, Result<Option<SigningLogRecord>, String>> {
        Box::pin(async move {
            let mut guard = self.client.lock().await;
            let client = Self::get_client(&self.database_url, &mut guard).await?;
            let row = client
                .query_opt(
                    "SELECT id, user_id, entity_type, entity_id, title, payload_sha256, signature_base64, public_key_base64, certificate_serial, amount_vnd, algorithm, status, signed_at FROM signing_logs WHERE user_id = $1 AND entity_id = $2 ORDER BY signed_at DESC LIMIT 1",
                    &[&user_id, &entity_id],
                )
                .await
                .map_err(|e| format!("Find signing log error: {e}"))?;
            Ok(row.map(|r| SigningLogRecord {
                id: r.get(0),
                user_id: r.get(1),
                entity_type: r.get(2),
                entity_id: r.get(3),
                title: r.get(4),
                payload_sha256: r.get(5),
                signature_base64: r.get(6),
                public_key_base64: r.get(7),
                certificate_serial: r.get(8),
                amount_vnd: r.get(9),
                algorithm: r.get(10),
                status: r.get(11),
                signed_at: r.get(12),
            }))
        })
    }
}

pub struct RedisReplayGuard {
    client: redis::Client,
    fallback: InMemoryReplayGuard,
}

impl RedisReplayGuard {
    pub fn new(redis_url: &str) -> Result<Self, String> {
        let client = redis::Client::open(redis_url).map_err(|e| format!("Redis open error: {e}"))?;
        Ok(Self {
            client,
            fallback: InMemoryReplayGuard::default(),
        })
    }
}

impl ReplayGuard for RedisReplayGuard {
    fn check_and_mark<'a>(&'a self, key: &'a str, ttl_seconds: u64) -> BoxFuture<'a, Result<bool, String>> {
        Box::pin(async move {
            if let Ok(mut conn) = self.client.get_multiplexed_async_connection().await {
                let res: redis::RedisResult<Option<String>> = redis::cmd("SET")
                    .arg(key)
                    .arg("1")
                    .arg("EX")
                    .arg(ttl_seconds)
                    .arg("NX")
                    .query_async(&mut conn)
                    .await;
                if let Ok(opt) = res {
                    return Ok(opt.is_some());
                }
            }
            self.fallback.check_and_mark(key, ttl_seconds).await
        })
    }
}
