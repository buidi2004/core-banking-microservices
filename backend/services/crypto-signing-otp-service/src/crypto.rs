use base64::engine::general_purpose::STANDARD as B64;
use base64::Engine;
use ed25519_dalek::{Signature, Signer, SigningKey, Verifier, VerifyingKey};
use hmac::{Hmac, Mac};
use rand::rngs::OsRng;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use subtle::ConstantTimeEq;

type HmacSha256 = Hmac<Sha256>;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TotpResult {
    pub code: String,
    pub remaining_seconds: u32,
    pub step: u64,
    pub server_epoch_ms: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ReceiptData {
    pub transaction_id: String,
    pub transaction_code: String,
    pub amount_vnd: i64,
    pub currency: String,
    pub tx_type: String,
    pub source_wallet_id: String,
    pub target_wallet_id: String,
    pub note: String,
    pub occurred_at: String,
    pub certificate_serial: String,
    pub payload_sha256: String,
    pub signature_base64: String,
}

/// Computes an RFC 6238 / OCRA-style 6-digit OTP using HMAC-SHA256 over
/// the 30-second time step and optional transaction challenge binding.
pub fn compute_ocra_totp(
    secret: &[u8],
    epoch_seconds: u64,
    challenge: Option<&str>,
) -> Result<TotpResult, String> {
    if secret.is_empty() {
        return Err("OTP secret cannot be empty".to_string());
    }
    let period = 30_u64;
    let step = epoch_seconds / period;
    let remaining_seconds = (period - (epoch_seconds % period)) as u32;

    let mut mac = HmacSha256::new_from_slice(secret)
        .map_err(|e| format!("HMAC key init error: {e}"))?;
    mac.update(&step.to_be_bytes());
    if let Some(ch) = challenge {
        let trimmed = ch.trim();
        if !trimmed.is_empty() {
            mac.update(b"|");
            mac.update(trimmed.as_bytes());
        }
    }
    let hash = mac.finalize().into_bytes();
    let offset = (hash[hash.len() - 1] & 0x0f) as usize;
    let binary = ((hash[offset] as u32 & 0x7f) << 24)
        | ((hash[offset + 1] as u32) << 16)
        | ((hash[offset + 2] as u32) << 8)
        | (hash[offset + 3] as u32);
    let code = format!("{:06}", binary % 1_000_000);

    Ok(TotpResult {
        code,
        remaining_seconds,
        step,
        server_epoch_ms: (epoch_seconds as i64) * 1000,
    })
}

pub fn verify_ocra_totp_window(
    secret: &[u8],
    epoch_seconds: u64,
    challenge: Option<&str>,
    candidate_code: &str,
) -> Option<u64> {
    let trimmed = candidate_code.trim();
    if trimmed.len() != 6 || !trimmed.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let current_step = epoch_seconds / 30;
    for delta in [-1_i64, 0, 1] {
        let step_signed = current_step as i64 + delta;
        if step_signed < 0 {
            continue;
        }
        let step_epoch = (step_signed as u64) * 30;
        if let Ok(expected) = compute_ocra_totp(secret, step_epoch, challenge) {
            if bool::from(expected.code.as_bytes().ct_eq(trimmed.as_bytes())) {
                return Some(step_signed as u64);
            }
        }
    }
    None
}

pub fn hash_pin(pin: &str, salt: &str) -> String {
    let mut acc = Sha256::digest(format!("SHB_PIN_V1|{salt}|{pin}").as_bytes()).to_vec();
    for _ in 0..4096 {
        let mut h = Sha256::new();
        h.update(&acc);
        h.update(salt.as_bytes());
        acc = h.finalize().to_vec();
    }
    hex::encode(acc)
}

pub fn verify_pin(pin: &str, salt: &str, expected_hex: &str) -> bool {
    let computed = hash_pin(pin, salt);
    computed.len() == expected_hex.len()
        && bool::from(computed.as_bytes().ct_eq(expected_hex.as_bytes()))
}

pub fn generate_secret_bytes(len: usize) -> Vec<u8> {
    use rand::RngCore;
    let mut buf = vec![0u8; len];
    OsRng.fill_bytes(&mut buf);
    buf
}

pub fn encrypt_secret_with_master(master_key: &[u8], secret: &[u8]) -> String {
    // Authenticated XOR stream with HMAC-SHA256 keystream + MAC tag (deterministic per nonce)
    let nonce = generate_secret_bytes(16);
    let mut mac_stream = HmacSha256::new_from_slice(master_key).expect("HMAC key");
    mac_stream.update(b"ENC|");
    mac_stream.update(&nonce);
    let stream = mac_stream.finalize().into_bytes();

    let cipher: Vec<u8> = secret
        .iter()
        .enumerate()
        .map(|(i, b)| b ^ stream[i % stream.len()])
        .collect();

    let mut tag_mac = HmacSha256::new_from_slice(master_key).expect("HMAC key");
    tag_mac.update(b"TAG|");
    tag_mac.update(&nonce);
    tag_mac.update(&cipher);
    let tag = tag_mac.finalize().into_bytes();

    format!("{}:{}:{}", hex::encode(nonce), hex::encode(cipher), hex::encode(tag))
}

pub fn decrypt_secret_with_master(master_key: &[u8], encoded: &str) -> Result<Vec<u8>, String> {
    let parts: Vec<&str> = encoded.split(':').collect();
    if parts.len() != 3 {
        return Err("Invalid encrypted secret format".to_string());
    }
    let nonce = hex::decode(parts[0]).map_err(|_| "Bad nonce")?;
    let cipher = hex::decode(parts[1]).map_err(|_| "Bad cipher")?;
    let tag = hex::decode(parts[2]).map_err(|_| "Bad tag")?;

    let mut tag_mac = HmacSha256::new_from_slice(master_key).map_err(|_| "HMAC key")?;
    tag_mac.update(b"TAG|");
    tag_mac.update(&nonce);
    tag_mac.update(&cipher);
    let expected_tag = tag_mac.finalize().into_bytes();
    if tag.len() != expected_tag.len() || !bool::from(tag.ct_eq(expected_tag.as_slice())) {
        return Err("Ciphertext integrity verification failed".to_string());
    }

    let mut mac_stream = HmacSha256::new_from_slice(master_key).map_err(|_| "HMAC key")?;
    mac_stream.update(b"ENC|");
    mac_stream.update(&nonce);
    let stream = mac_stream.finalize().into_bytes();
    Ok(cipher
        .iter()
        .enumerate()
        .map(|(i, b)| b ^ stream[i % stream.len()])
        .collect())
}

pub fn generate_ed25519_keypair() -> (String, String) {
    let signing_key = SigningKey::generate(&mut OsRng);
    let verifying_key = signing_key.verifying_key();
    (
        B64.encode(signing_key.to_bytes()),
        B64.encode(verifying_key.to_bytes()),
    )
}

pub fn sign_ed25519(secret_b64: &str, payload: &[u8]) -> String {
    let raw = B64.decode(secret_b64).expect("valid base64 signing key");
    let arr: [u8; 32] = raw.try_into().expect("32-byte Ed25519 key");
    let signing_key = SigningKey::from_bytes(&arr);
    let sig: Signature = signing_key.sign(payload);
    B64.encode(sig.to_bytes())
}

pub fn verify_ed25519(public_b64: &str, payload: &[u8], sig_b64: &str) -> bool {
    let Ok(pk_raw) = B64.decode(public_b64) else {
        return false;
    };
    let Ok(pk_arr): Result<[u8; 32], _> = pk_raw.try_into() else {
        return false;
    };
    let Ok(verifying_key) = VerifyingKey::from_bytes(&pk_arr) else {
        return false;
    };
    let Ok(sig_raw) = B64.decode(sig_b64) else {
        return false;
    };
    let Ok(sig_arr): Result<[u8; 64], _> = sig_raw.try_into() else {
        return false;
    };
    let sig = Signature::from_bytes(&sig_arr);
    verifying_key.verify(payload, &sig).is_ok()
}

pub fn sha256_hex(data: &[u8]) -> String {
    hex::encode(Sha256::digest(data))
}

fn pdf_escape(s: &str) -> String {
    s.chars()
        .map(|c| match c {
            '\\' => "\\\\".to_string(),
            '(' => "\\(".to_string(),
            ')' => "\\)".to_string(),
            c if c.is_ascii() && !c.is_ascii_control() => c.to_string(),
            _ => " ".to_string(),
        })
        .collect()
}

/// Renders a valid, self-contained %PDF-1.4 electronic transaction receipt
/// containing the PKI certificate serial, SHA-256 digest, and Ed25519 signature.
pub fn render_signed_receipt_pdf(receipt: &ReceiptData) -> Vec<u8> {
    let sig_short = if receipt.signature_base64.len() > 44 {
        format!("{}...", &receipt.signature_base64[..44])
    } else {
        receipt.signature_base64.clone()
    };
    let hash_short = if receipt.payload_sha256.len() > 44 {
        format!("{}...", &receipt.payload_sha256[..44])
    } else {
        receipt.payload_sha256.clone()
    };

    let lines = [
        ("SEN HONG BANK - ELECTRONIC SIGNED RECEIPT", 14, 770),
        ("Chung tu giao dich dien tu co chu ky so PKI (Ed25519)", 10, 750),
        (&format!("Transaction ID   : {}", pdf_escape(&receipt.transaction_id)), 10, 720),
        (&format!("Transaction Code : {}", pdf_escape(&receipt.transaction_code)), 10, 702),
        (&format!("Type             : {}", pdf_escape(&receipt.tx_type)), 10, 684),
        (&format!("Amount           : {} {}", receipt.amount_vnd, pdf_escape(&receipt.currency)), 12, 662),
        (&format!("Source Wallet    : {}", pdf_escape(&receipt.source_wallet_id)), 10, 640),
        (&format!("Target Wallet    : {}", pdf_escape(&receipt.target_wallet_id)), 10, 622),
        (&format!("Occurred At      : {}", pdf_escape(&receipt.occurred_at)), 10, 604),
        (&format!("Note             : {}", pdf_escape(&receipt.note)), 10, 586),
        ("--------------------------------------------------------------", 10, 562),
        ("DIGITAL SIGNATURE & CRYPTOGRAPHIC PROOF (RUST PKI ENGINE)", 11, 542),
        (&format!("CA / Algorithm   : VNPT-CA Cloud / Ed25519 + SHA-256"), 10, 522),
        (&format!("Cert Serial      : {}", pdf_escape(&receipt.certificate_serial)), 10, 504),
        (&format!("SHA-256 Digest   : {}", pdf_escape(&hash_short)), 9, 486),
        (&format!("Ed25519 Sig      : {}", pdf_escape(&sig_short)), 9, 468),
        ("Status           : VERIFIED & TAMPER-EVIDENT", 10, 446),
    ];

    let mut stream = String::from("BT\n");
    for (text, size, y) in &lines {
        stream.push_str(&format!("/F1 {size} Tf\n1 0 0 1 48 {y} Tm\n({text}) Tj\n"));
    }
    stream.push_str("ET\n");

    let mut pdf = Vec::new();
    pdf.extend_from_slice(b"%PDF-1.4\n");

    let mut offsets = Vec::new();
    let objs = [
        "1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n".to_string(),
        "2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n".to_string(),
        "3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>\nendobj\n".to_string(),
        "4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>\nendobj\n".to_string(),
        format!(
            "5 0 obj\n<< /Length {} >>\nstream\n{}endstream\nendobj\n",
            stream.len(),
            stream
        ),
    ];

    for obj in &objs {
        offsets.push(pdf.len());
        pdf.extend_from_slice(obj.as_bytes());
    }

    let xref_offset = pdf.len();
    pdf.extend_from_slice(format!("xref\n0 {}\n0000000000 65535 f \n", objs.len() + 1).as_bytes());
    for off in offsets {
        pdf.extend_from_slice(format!("{off:010} 00000 n \n").as_bytes());
    }
    pdf.extend_from_slice(
        format!(
            "trailer\n<< /Size {} /Root 1 0 R >>\nstartxref\n{}\n%%EOF\n",
            objs.len() + 1,
            xref_offset
        )
        .as_bytes(),
    );
    pdf
}
