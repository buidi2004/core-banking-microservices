use axum::extract::{Path, State};
use axum::http::{header, HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::routing::{get, post};
use axum::{Json, Router};
use chrono::{Duration, Utc};
use serde::Deserialize;
use serde_json::{json, Value};
use std::sync::Arc;
use subtle::ConstantTimeEq;
use uuid::Uuid;

use crate::crypto::{
    compute_ocra_totp, decrypt_secret_with_master, encrypt_secret_with_master,
    generate_ed25519_keypair, generate_secret_bytes, hash_pin, render_signed_receipt_pdf,
    sha256_hex, sign_ed25519, verify_ed25519, verify_ocra_totp_window, verify_pin, ReceiptData,
};
use crate::repo::{
    CryptoStore, EnrollmentRecord, InMemoryCryptoStore, InMemoryReplayGuard, ReplayGuard,
    SigningLogRecord,
};

#[derive(Clone)]
pub struct AppState {
    pub store: Arc<dyn CryptoStore>,
    pub replay_guard: Arc<dyn ReplayGuard>,
    pub internal_api_key: String,
    pub master_key: Vec<u8>,
}

impl AppState {
    pub fn in_memory(internal_api_key: &str, master_key: &str) -> Self {
        Self {
            store: Arc::new(InMemoryCryptoStore::default()),
            replay_guard: Arc::new(InMemoryReplayGuard::default()),
            internal_api_key: internal_api_key.to_string(),
            master_key: sha256_key(master_key),
        }
    }

    pub fn with_backends(
        store: Arc<dyn CryptoStore>,
        replay_guard: Arc<dyn ReplayGuard>,
        internal_api_key: String,
        master_key: String,
    ) -> Self {
        Self {
            store,
            replay_guard,
            internal_api_key,
            master_key: sha256_key(&master_key),
        }
    }

    pub async fn activate_user(
        &self,
        user_id: &str,
        req: ActivateRequest,
    ) -> Result<Value, (StatusCode, &'static str, String)> {
        let pin = req.smart_otp_pin.trim();
        if pin.len() != 6 || !pin.bytes().all(|b| b.is_ascii_digit()) {
            return Err((
                StatusCode::BAD_REQUEST,
                "INVALID_PIN",
                "Mã PIN Smart OTP phải gồm đúng 6 chữ số".to_string(),
            ));
        }
        let now = Utc::now();
        let salt = Uuid::new_v4().to_string();
        let pin_hash = hash_pin(pin, &salt);
        let totp_secret = generate_secret_bytes(32);
        let encrypted_totp = encrypt_secret_with_master(&self.master_key, &totp_secret);
        let (ed_sk, ed_pk) = generate_ed25519_keypair();
        let encrypted_ed_sk = encrypt_secret_with_master(&self.master_key, ed_sk.as_bytes());
        let cert_serial = format!(
            "SHB-PKI-{}-{}",
            now.format("%Y"),
            &Uuid::new_v4().simple().to_string()[..8].to_uppercase()
        );
        let valid_from = now.format("%d/%m/%Y").to_string();
        let valid_until = (now + Duration::days(1095)).format("%d/%m/%Y").to_string();

        let rec = EnrollmentRecord {
            user_id: user_id.to_string(),
            device_id: req.device_id.unwrap_or_else(|| format!("dev-{}", user_id)),
            device_name: req
                .device_name
                .unwrap_or_else(|| "Hardware Keystore / Secure Enclave".to_string()),
            signer_name: req
                .signer_name
                .filter(|s| !s.trim().is_empty())
                .unwrap_or_else(|| "CHỦ TÀI KHOẢN SEN HỒNG".to_string()),
            pin_salt: salt,
            pin_hash,
            encrypted_totp_secret: encrypted_totp,
            encrypted_ed25519_secret: encrypted_ed_sk,
            public_key_base64: ed_pk.clone(),
            certificate_serial: cert_serial.clone(),
            ca_provider: "VNPT-CA Cloud Identity CA (Ed25519 HSM)".to_string(),
            valid_from: valid_from.clone(),
            valid_until: valid_until.clone(),
            smart_otp_enabled: true,
            biometric_binding: req.biometric_binding.unwrap_or(true),
            created_at: now,
            updated_at: now,
        };

        self.store
            .upsert_enrollment(rec.clone())
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))?;

        Ok(enrollment_status_json(&rec, &[]))
    }

    pub async fn generate_smart_otp(
        &self,
        user_id: &str,
        req: GenerateOtpRequest,
    ) -> Result<Value, (StatusCode, &'static str, String)> {
        let rec = self
            .store
            .get_enrollment(user_id)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))?
            .ok_or((
                StatusCode::NOT_FOUND,
                "NOT_ENROLLED",
                "Smart OTP chưa được kích hoạt trên thiết bị này".to_string(),
            ))?;

        if !rec.smart_otp_enabled {
            return Err((
                StatusCode::FORBIDDEN,
                "SMART_OTP_DISABLED",
                "Smart OTP đang tạm tắt trên thiết bị".to_string(),
            ));
        }

        let bio_ok = req.biometric_verified.unwrap_or(false) && rec.biometric_binding;
        if !bio_ok {
            let pin = req.smart_otp_pin.as_deref().unwrap_or("").trim();
            if !verify_pin(pin, &rec.pin_salt, &rec.pin_hash) {
                return Err((
                    StatusCode::FORBIDDEN,
                    "INVALID_SMART_OTP_PIN",
                    "Mã PIN Smart OTP không chính xác".to_string(),
                ));
            }
        }

        let secret = decrypt_secret_with_master(&self.master_key, &rec.encrypted_totp_secret)
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "CRYPTO_ERROR", e))?;
        let epoch_sec = Utc::now().timestamp().max(0) as u64;
        let totp = compute_ocra_totp(&secret, epoch_sec, req.transaction_challenge.as_deref())
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "CRYPTO_ERROR", e))?;

        Ok(json!({
            "otpCode": totp.code,
            "remainingSeconds": totp.remaining_seconds,
            "step": totp.step,
            "serverEpochMs": totp.server_epoch_ms,
            "challengeId": Uuid::new_v4().to_string(),
            "deviceId": rec.device_id,
            "algorithm": "OCRA-HMAC-SHA256-6D"
        }))
    }

    pub async fn verify_smart_otp(
        &self,
        user_id: &str,
        req: VerifyOtpRequest,
    ) -> Result<Value, (StatusCode, &'static str, String)> {
        let rec = self
            .store
            .get_enrollment(user_id)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))?
            .ok_or((
                StatusCode::NOT_FOUND,
                "NOT_ENROLLED",
                "Smart OTP chưa được kích hoạt".to_string(),
            ))?;

        let secret = decrypt_secret_with_master(&self.master_key, &rec.encrypted_totp_secret)
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "CRYPTO_ERROR", e))?;
        let epoch_sec = Utc::now().timestamp().max(0) as u64;

        let matched_step = verify_ocra_totp_window(
            &secret,
            epoch_sec,
            req.transaction_challenge.as_deref(),
            &req.otp_code,
        )
        .ok_or((
            StatusCode::BAD_REQUEST,
            "INVALID_OTP",
            "Mã Smart OTP không hợp lệ hoặc đã hết hạn".to_string(),
        ))?;

        let challenge_part = req
            .transaction_challenge
            .as_deref()
            .unwrap_or("TOTP")
            .trim();
        let replay_key = format!(
            "crypto:otp:used:{user_id}:{matched_step}:{}:{challenge_part}",
            req.otp_code.trim()
        );
        let fresh = self
            .replay_guard
            .check_and_mark(&replay_key, 120)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "REPLAY_STORE_ERROR", e))?;
        if !fresh {
            return Err((
                StatusCode::CONFLICT,
                "OTP_ALREADY_USED",
                "Mã Smart OTP đã được sử dụng trước đó (chống phát lại)".to_string(),
            ));
        }

        Ok(json!({
            "valid": true,
            "step": matched_step,
            "verifiedAt": Utc::now().to_rfc3339(),
            "verifiedToken": format!("sotp_{}", Uuid::new_v4().simple()),
        }))
    }

    pub async fn sign_payload(
        &self,
        user_id: &str,
        req: SignPayloadRequest,
    ) -> Result<SigningLogRecord, (StatusCode, &'static str, String)> {
        let rec = self
            .store
            .get_enrollment(user_id)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))?
            .ok_or((
                StatusCode::NOT_FOUND,
                "NOT_ENROLLED",
                "Chưa kích hoạt Chứng thư số PKI / Smart OTP".to_string(),
            ))?;

        let sk_bytes = decrypt_secret_with_master(&self.master_key, &rec.encrypted_ed25519_secret)
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "CRYPTO_ERROR", e))?;
        let sk_b64 = String::from_utf8(sk_bytes)
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "CRYPTO_ERROR", e.to_string()))?;

        let payload_bytes = req.payload_text.as_bytes();
        let digest = sha256_hex(payload_bytes);
        let sig_b64 = sign_ed25519(&sk_b64, payload_bytes);

        let entry = SigningLogRecord {
            id: Uuid::new_v4().to_string(),
            user_id: user_id.to_string(),
            entity_type: req.entity_type.unwrap_or_else(|| "TRANSACTION".to_string()),
            entity_id: req.entity_id.unwrap_or_else(|| Uuid::new_v4().to_string()),
            title: req.title.unwrap_or_else(|| {
                let preview: String = req.payload_text.chars().take(60).collect();
                preview
            }),
            payload_sha256: digest,
            signature_base64: sig_b64,
            public_key_base64: rec.public_key_base64.clone(),
            certificate_serial: rec.certificate_serial.clone(),
            amount_vnd: req.amount_vnd.unwrap_or(0),
            algorithm: "Ed25519-SHA256".to_string(),
            status: "SIGNED".to_string(),
            signed_at: Utc::now(),
        };

        self.store
            .append_signing_log(entry)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))
    }

    pub async fn sign_receipt(
        &self,
        user_id: &str,
        transaction_id: &str,
        req: SignReceiptHttpRequest,
    ) -> Result<(SigningLogRecord, Vec<u8>), (StatusCode, &'static str, String)> {
        let rec = match self
            .store
            .get_enrollment(user_id)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))?
        {
            Some(existing) => existing,
            None => {
                // Auto-provision PKI certificate on first electronic receipt signing if user has none yet
                let _ = self
                    .activate_user(
                        user_id,
                        ActivateRequest {
                            device_id: Some(format!("auto-pki-{user_id}")),
                            device_name: Some("Sen Hong Cloud PKI Vault".to_string()),
                            smart_otp_pin: "000000".to_string(),
                            biometric_binding: Some(true),
                            signer_name: req.signer_name.clone(),
                        },
                    )
                    .await?;
                self.store
                    .get_enrollment(user_id)
                    .await
                    .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", e))?
                    .expect("auto-enrolled PKI")
            }
        };

        let tx_code = req
            .transaction_code
            .unwrap_or_else(|| transaction_id.to_string());
        let amount = req.amount_vnd.unwrap_or(0);
        let currency = req.currency.unwrap_or_else(|| "VND".to_string());
        let tx_type = req.tx_type.unwrap_or_else(|| "TRANSFER".to_string());
        let source_wallet = req.source_wallet_id.unwrap_or_else(|| "N/A".to_string());
        let target_wallet = req.target_wallet_id.unwrap_or_else(|| "N/A".to_string());
        let note = req.note.unwrap_or_else(|| "Giao dich dien tu Sen Hong Bank".to_string());
        let occurred_at = req.occurred_at.unwrap_or_else(|| Utc::now().to_rfc3339());

        let canonical = format!(
            "SHB_RECEIPT_V1|{transaction_id}|{tx_code}|{amount}|{currency}|{tx_type}|{source_wallet}|{target_wallet}|{occurred_at}"
        );
        let log = self
            .sign_payload(
                user_id,
                SignPayloadRequest {
                    entity_type: Some("RECEIPT_PDF".to_string()),
                    entity_id: Some(transaction_id.to_string()),
                    title: Some(format!("Biên lai điện tử {tx_code} ({amount} {currency})")),
                    payload_text: canonical,
                    amount_vnd: Some(amount),
                },
            )
            .await?;

        let pdf_bytes = render_signed_receipt_pdf(&ReceiptData {
            transaction_id: transaction_id.to_string(),
            transaction_code: tx_code,
            amount_vnd: amount,
            currency,
            tx_type,
            source_wallet_id: source_wallet,
            target_wallet_id: target_wallet,
            note,
            occurred_at,
            certificate_serial: rec.certificate_serial,
            payload_sha256: log.payload_sha256.clone(),
            signature_base64: log.signature_base64.clone(),
        });

        Ok((log, pdf_bytes))
    }
}

fn sha256_key(raw: &str) -> Vec<u8> {
    use sha2::{Digest, Sha256};
    Sha256::digest(raw.as_bytes()).to_vec()
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ActivateRequest {
    pub device_id: Option<String>,
    pub device_name: Option<String>,
    pub smart_otp_pin: String,
    pub biometric_binding: Option<bool>,
    pub signer_name: Option<String>,
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ChangePinRequest {
    pub old_pin: String,
    pub new_pin: String,
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ToggleSettingsRequest {
    pub smart_otp_enabled: Option<bool>,
    pub biometric_binding: Option<bool>,
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GenerateOtpRequest {
    pub smart_otp_pin: Option<String>,
    pub transaction_challenge: Option<String>,
    pub biometric_verified: Option<bool>,
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct VerifyOtpRequest {
    pub otp_code: String,
    pub transaction_challenge: Option<String>,
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SignPayloadRequest {
    pub entity_type: Option<String>,
    pub entity_id: Option<String>,
    pub title: Option<String>,
    pub payload_text: String,
    pub amount_vnd: Option<i64>,
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct VerifySignatureHttpRequest {
    pub payload_text: String,
    pub signature_base64: String,
    pub public_key_base64: String,
}

#[derive(Debug, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub struct SignReceiptHttpRequest {
    pub transaction_code: Option<String>,
    pub amount_vnd: Option<i64>,
    pub currency: Option<String>,
    pub tx_type: Option<String>,
    pub source_wallet_id: Option<String>,
    pub target_wallet_id: Option<String>,
    pub note: Option<String>,
    pub occurred_at: Option<String>,
    pub signer_name: Option<String>,
}

pub fn build_router(state: AppState) -> Router {
    Router::new()
        .route("/healthz", get(healthz))
        .route("/readyz", get(healthz))
        .route("/api/v1/crypto/smart-otp/status", get(get_status))
        .route("/api/v1/crypto/smart-otp/activate", post(activate))
        .route("/api/v1/crypto/smart-otp/change-pin", post(change_pin))
        .route("/api/v1/crypto/smart-otp/toggle-settings", post(toggle_settings))
        .route("/api/v1/crypto/smart-otp/sync", post(sync_time))
        .route("/api/v1/crypto/smart-otp/generate", post(generate_otp))
        .route("/api/v1/crypto/smart-otp/verify", post(verify_otp))
        .route("/api/v1/crypto/pki/sign", post(sign_pki))
        .route("/api/v1/crypto/pki/verify", post(verify_pki))
        .route("/api/v1/crypto/pki/logs", get(list_logs))
        .route("/api/v1/crypto/receipts/:transaction_id/sign", post(sign_receipt_json))
        .route("/api/v1/crypto/receipts/:transaction_id/signed.pdf", get(download_signed_receipt_pdf))
        .route("/internal/v1/crypto/verify-otp", post(internal_verify_otp))
        .with_state(state)
}

async fn healthz() -> Json<Value> {
    Json(json!({
        "success": true,
        "message": "UP",
        "data": {
            "status": "UP",
            "service": "crypto-signing-otp-service",
            "language": "rust",
            "database": "postgresql"
        },
        "errorCode": null
    }))
}

async fn get_status(State(state): State<AppState>, headers: HeaderMap) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };

    match state.store.get_enrollment(&user_id).await {
        Ok(Some(rec)) => {
            let logs = state.store.list_signing_logs(&user_id, 20).await.unwrap_or_default();
            ok_json("Smart OTP & PKI status retrieved", enrollment_status_json(&rec, &logs))
        }
        Ok(None) => {
            let now_ms = Utc::now().timestamp_millis();
            ok_json(
                "Smart OTP not yet activated",
                json!({
                    "activated": false,
                    "userId": user_id,
                    "smartOtpEnabled": false,
                    "biometricBinding": false,
                    "serverEpochMs": now_ms,
                    "remainingSeconds": 30 - (Utc::now().timestamp().max(0) % 30),
                    "signingLogs": []
                }),
            )
        }
        Err(e) => err_json(StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", &e),
    }
}

async fn activate(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<ActivateRequest>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    match state.activate_user(&user_id, req).await {
        Ok(data) => ok_json("Kích hoạt Smart OTP & Chứng thư số PKI thành công", data),
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

async fn change_pin(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<ChangePinRequest>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    let new_pin = req.new_pin.trim();
    if new_pin.len() != 6 || !new_pin.bytes().all(|b| b.is_ascii_digit()) {
        return err_json(StatusCode::BAD_REQUEST, "INVALID_PIN", "Mã PIN mới phải gồm 6 chữ số");
    }
    let mut rec = match state.store.get_enrollment(&user_id).await {
        Ok(Some(r)) => r,
        Ok(None) => return err_json(StatusCode::NOT_FOUND, "NOT_ENROLLED", "Chưa kích hoạt Smart OTP"),
        Err(e) => return err_json(StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", &e),
    };
    if !verify_pin(req.old_pin.trim(), &rec.pin_salt, &rec.pin_hash) {
        return err_json(StatusCode::FORBIDDEN, "INVALID_OLD_PIN", "Mã PIN Smart OTP cũ không đúng");
    }
    let new_salt = Uuid::new_v4().to_string();
    rec.pin_hash = hash_pin(new_pin, &new_salt);
    rec.pin_salt = new_salt;
    rec.updated_at = Utc::now();

    match state.store.upsert_enrollment(rec).await {
        Ok(_) => ok_json("Đổi mã PIN Smart OTP thành công", json!({"updated": true})),
        Err(e) => err_json(StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", &e),
    }
}

async fn toggle_settings(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<ToggleSettingsRequest>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    let mut rec = match state.store.get_enrollment(&user_id).await {
        Ok(Some(r)) => r,
        Ok(None) => return err_json(StatusCode::NOT_FOUND, "NOT_ENROLLED", "Chưa kích hoạt Smart OTP"),
        Err(e) => return err_json(StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", &e),
    };
    if let Some(v) = req.smart_otp_enabled {
        rec.smart_otp_enabled = v;
    }
    if let Some(v) = req.biometric_binding {
        rec.biometric_binding = v;
    }
    rec.updated_at = Utc::now();
    match state.store.upsert_enrollment(rec.clone()).await {
        Ok(_) => {
            let logs = state.store.list_signing_logs(&user_id, 20).await.unwrap_or_default();
            ok_json("Cập nhật cài đặt Smart OTP thành công", enrollment_status_json(&rec, &logs))
        }
        Err(e) => err_json(StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", &e),
    }
}

async fn sync_time(State(state): State<AppState>, headers: HeaderMap) -> Response {
    let _user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    let _ = state;
    let now = Utc::now();
    let epoch_s = now.timestamp().max(0) as u64;
    ok_json(
        "Đồng bộ thời gian máy chủ Smart OTP thành công",
        json!({
            "serverEpochMs": now.timestamp_millis(),
            "serverIsoTime": now.to_rfc3339(),
            "stepSeconds": 30,
            "remainingSeconds": 30 - (epoch_s % 30),
            "driftSeconds": 0.01
        }),
    )
}

async fn generate_otp(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<GenerateOtpRequest>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    match state.generate_smart_otp(&user_id, req).await {
        Ok(data) => ok_json("Sinh mã Smart OTP thành công", data),
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

async fn verify_otp(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<VerifyOtpRequest>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    match state.verify_smart_otp(&user_id, req).await {
        Ok(data) => ok_json("Xác thực Smart OTP thành công", data),
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

async fn sign_pki(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<SignPayloadRequest>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    match state.sign_payload(&user_id, req).await {
        Ok(entry) => ok_json("Ký số PKI thành công", serde_json::to_value(entry).unwrap()),
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

async fn verify_pki(Json(req): Json<VerifySignatureHttpRequest>) -> Response {
    let digest = sha256_hex(req.payload_text.as_bytes());
    let valid = verify_ed25519(
        req.public_key_base64.trim(),
        req.payload_text.as_bytes(),
        req.signature_base64.trim(),
    );
    ok_json(
        if valid {
            "Chữ ký số PKI hợp lệ"
        } else {
            "Chữ ký số PKI không hợp lệ hoặc dữ liệu đã bị thay đổi"
        },
        json!({
            "valid": valid,
            "payloadSha256": digest,
            "algorithm": "Ed25519-SHA256"
        }),
    )
}

async fn list_logs(State(state): State<AppState>, headers: HeaderMap) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    match state.store.list_signing_logs(&user_id, 50).await {
        Ok(logs) => ok_json("Lấy nhật ký ký số thành công", serde_json::to_value(logs).unwrap()),
        Err(e) => err_json(StatusCode::INTERNAL_SERVER_ERROR, "DB_ERROR", &e),
    }
}

async fn sign_receipt_json(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(transaction_id): Path<String>,
    body: Option<Json<SignReceiptHttpRequest>>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    let req = body.map(|b| b.0).unwrap_or_default();
    match state.sign_receipt(&user_id, &transaction_id, req).await {
        Ok((log, pdf_bytes)) => {
            use base64::Engine;
            let pdf_b64 = base64::engine::general_purpose::STANDARD.encode(&pdf_bytes);
            ok_json(
                "Đã ký số biên lai giao dịch điện tử",
                json!({
                    "log": log,
                    "pdfSizeBytes": pdf_bytes.len(),
                    "pdfBase64": pdf_b64
                }),
            )
        }
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

async fn download_signed_receipt_pdf(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(transaction_id): Path<String>,
) -> Response {
    let user_id = match require_user(&headers) {
        Ok(u) => u,
        Err(resp) => return resp,
    };
    match state
        .sign_receipt(&user_id, &transaction_id, SignReceiptHttpRequest::default())
        .await
    {
        Ok((_log, pdf_bytes)) => (
            StatusCode::OK,
            [
                (header::CONTENT_TYPE, "application/pdf"),
                (
                    header::CONTENT_DISPOSITION,
                    "inline; filename=signed-receipt.pdf",
                ),
            ],
            pdf_bytes,
        )
            .into_response(),
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
struct InternalVerifyOtpRequest {
    user_id: String,
    otp_code: String,
    transaction_challenge: Option<String>,
}

async fn internal_verify_otp(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<InternalVerifyOtpRequest>,
) -> Response {
    let provided = headers
        .get("x-internal-key")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    let expected = state.internal_api_key.as_bytes();
    let ok = !expected.is_empty()
        && expected.len() == provided.len()
        && bool::from(expected.ct_eq(provided.as_bytes()));
    if !ok {
        return err_json(StatusCode::UNAUTHORIZED, "UNAUTHORIZED", "Invalid X-Internal-Key");
    }
    match state
        .verify_smart_otp(
            &req.user_id,
            VerifyOtpRequest {
                otp_code: req.otp_code,
                transaction_challenge: req.transaction_challenge,
            },
        )
        .await
    {
        Ok(data) => ok_json("Internal Smart OTP verified", data),
        Err((status, code, msg)) => err_json(status, code, &msg),
    }
}

fn enrollment_status_json(rec: &EnrollmentRecord, logs: &[SigningLogRecord]) -> Value {
    let now = Utc::now();
    let epoch_s = now.timestamp().max(0) as u64;
    json!({
        "activated": true,
        "userId": rec.user_id,
        "deviceId": rec.device_id,
        "deviceName": rec.device_name,
        "signerName": rec.signer_name,
        "smartOtpEnabled": rec.smart_otp_enabled,
        "biometricBinding": rec.biometric_binding,
        "caProvider": rec.ca_provider,
        "algorithm": "Ed25519 / SHA-256 HSM",
        "certificateSerial": rec.certificate_serial,
        "publicKeyBase64": rec.public_key_base64,
        "validFrom": rec.valid_from,
        "validUntil": rec.valid_until,
        "serverEpochMs": now.timestamp_millis(),
        "remainingSeconds": 30 - (epoch_s % 30),
        "signingLogs": logs
    })
}

fn require_user(headers: &HeaderMap) -> Result<String, Response> {
    let user_id = headers
        .get("x-user-id")
        .and_then(|v| v.to_str().ok())
        .map(str::trim)
        .unwrap_or("");
    if user_id.is_empty() {
        return Err(err_json(
            StatusCode::UNAUTHORIZED,
            "UNAUTHORIZED",
            "Missing trusted header X-User-Id",
        ));
    }
    Ok(user_id.to_string())
}

fn ok_json(message: &str, data: Value) -> Response {
    (
        StatusCode::OK,
        Json(json!({
            "success": true,
            "message": message,
            "data": data,
            "errorCode": null
        })),
    )
        .into_response()
}

fn err_json(status: StatusCode, code: &str, message: &str) -> Response {
    (
        status,
        Json(json!({
            "success": false,
            "message": message,
            "data": null,
            "errorCode": code
        })),
    )
        .into_response()
}
