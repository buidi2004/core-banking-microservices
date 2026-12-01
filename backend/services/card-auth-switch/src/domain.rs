use rand::Rng;

pub const ENGINE_VERSION: &str = "rust-switch-v1";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AuthChannel {
    Pos,
    Atm,
    Ecom,
    Contactless,
}

impl AuthChannel {
    pub fn from_proto(value: i32) -> Option<Self> {
        match value {
            1 => Some(Self::Pos),
            2 => Some(Self::Atm),
            3 => Some(Self::Ecom),
            4 => Some(Self::Contactless),
            _ => None,
        }
    }

    pub fn parse_str(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_uppercase().as_str() {
            "POS" => Some(Self::Pos),
            "ATM" => Some(Self::Atm),
            "ECOM" => Some(Self::Ecom),
            "CONTACTLESS" => Some(Self::Contactless),
            _ => None,
        }
    }
}

#[derive(Debug, Clone)]
pub struct CardState {
    pub status: String,
    pub online_payment: bool,
    pub intl_payment: bool,
    pub contactless: bool,
    pub atm_withdraw: bool,
    pub available_limit_vnd: i64,
}

#[derive(Debug, Clone)]
pub struct AuthRequest {
    pub pan: Option<String>,
    pub mti: String,
    pub channel: Option<AuthChannel>,
    pub amount_vnd: i64,
    pub pin_block_verified: bool,
    pub international: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AuthDecision {
    pub approved: bool,
    pub iso_response_code: &'static str,
    pub auth_code: Option<String>,
    pub decline_reason: Option<&'static str>,
    pub available_limit_after_vnd: i64,
    pub risk_decision: &'static str,
}

/// Validates a 16-digit PAN using the Luhn (mod 10) checksum.
pub fn is_valid_luhn(pan: &str) -> bool {
    let bytes = pan.as_bytes();
    if bytes.len() != 16 {
        return false;
    }

    let mut sum: u32 = 0;
    let mut alternate = false;
    for &b in bytes.iter().rev() {
        if !b.is_ascii_digit() {
            return false;
        }
        let mut n = u32::from(b - b'0');
        if alternate {
            n *= 2;
            if n > 9 {
                n = (n % 10) + 1;
            }
        }
        sum += n;
        alternate = !alternate;
    }
    sum % 10 == 0
}

pub fn mask_card_number(pan: &str) -> String {
    if pan.len() < 4 {
        return "•••• •••• •••• ••••".to_string();
    }
    let last4 = &pan[pan.len() - 4..];
    format!("•••• •••• •••• {last4}")
}

pub fn detect_scheme(pan: &str) -> &'static str {
    if pan.starts_with('4') {
        "VISA"
    } else if pan.starts_with("9704") {
        "NAPAS"
    } else {
        "UNKNOWN"
    }
}

pub fn generate_card_number(prefix: &str) -> Result<String, &'static str> {
    if prefix.is_empty() || prefix.len() >= 15 || !prefix.bytes().all(|b| b.is_ascii_digit()) {
        return Err("invalid card BIN prefix length or characters");
    }

    let mut rng = rand::thread_rng();
    let mut pan = String::with_capacity(16);
    pan.push_str(prefix);

    for _ in 0..(15 - prefix.len()) {
        let d: u8 = rng.gen_range(0..10);
        pan.push(char::from(b'0' + d));
    }

    let mut sum: u32 = 0;
    let mut alternate = true;
    for &b in pan.as_bytes().iter().rev() {
        let mut n = u32::from(b - b'0');
        if alternate {
            n *= 2;
            if n > 9 {
                n = (n % 10) + 1;
            }
        }
        sum += n;
        alternate = !alternate;
    }
    let check_digit = (10 - (sum % 10)) % 10;
    pan.push(char::from(b'0' + check_digit as u8));
    Ok(pan)
}

pub fn random_auth_code() -> String {
    let mut rng = rand::thread_rng();
    let bytes: [u8; 3] = rng.gen();
    format!("{:02X}{:02X}{:02X}", bytes[0], bytes[1], bytes[2])
}

/// Evaluates an ISO 8583 authorization request deterministically against card state.
pub fn evaluate_iso8583_authorization(card: &CardState, req: &AuthRequest) -> AuthDecision {
    let decline = |code: &'static str, reason: &'static str| AuthDecision {
        approved: false,
        iso_response_code: code,
        auth_code: None,
        decline_reason: Some(reason),
        available_limit_after_vnd: card.available_limit_vnd,
        risk_decision: "BLOCK",
    };

    if req.amount_vnd <= 0 {
        return decline("13", "INVALID_AMOUNT");
    }

    if let Some(pan) = req.pan.as_deref() {
        let trimmed = pan.trim();
        if !trimmed.is_empty() && !is_valid_luhn(trimmed) {
            return decline("14", "INVALID_CARD_NUMBER");
        }
    }

    if !card.status.trim().eq_ignore_ascii_case("ACTIVE") {
        return decline("05", "CARD_LOCKED");
    }

    let mti = req.mti.trim();
    if !mti.is_empty() && mti != "0100" && mti != "0200" {
        return decline("12", "UNSUPPORTED_MTI");
    }

    match req.channel {
        Some(AuthChannel::Ecom) => {
            if !card.online_payment {
                return decline("57", "CHANNEL_DISABLED");
            }
        }
        Some(AuthChannel::Atm) => {
            if !card.atm_withdraw {
                return decline("57", "CHANNEL_DISABLED");
            }
            if !req.pin_block_verified {
                return decline("55", "PIN_REQUIRED");
            }
        }
        Some(AuthChannel::Contactless) => {
            if !card.contactless {
                return decline("57", "CHANNEL_DISABLED");
            }
        }
        Some(AuthChannel::Pos) => {}
        None => return decline("57", "CHANNEL_DISABLED"),
    }

    if req.international && !card.intl_payment {
        return decline("57", "INTERNATIONAL_DISABLED");
    }

    if req.amount_vnd > card.available_limit_vnd {
        return decline("51", "INSUFFICIENT_CARD_LIMIT");
    }

    AuthDecision {
        approved: true,
        iso_response_code: "00",
        auth_code: Some(random_auth_code()),
        decline_reason: None,
        available_limit_after_vnd: card.available_limit_vnd - req.amount_vnd,
        risk_decision: "APPROVE",
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde::Deserialize;

    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct Vectors {
        luhn_vectors: Vec<LuhnVector>,
        authorization_cases: Vec<AuthCase>,
    }

    #[derive(Deserialize)]
    struct LuhnVector {
        pan: String,
        valid: bool,
        scheme: String,
        masked: Option<String>,
    }

    #[derive(Deserialize)]
    struct AuthCase {
        id: String,
        card: VectorCard,
        request: VectorRequest,
        expected: VectorExpected,
    }

    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct VectorCard {
        status: String,
        online_payment: bool,
        intl_payment: bool,
        contactless: bool,
        atm_withdraw: bool,
        available_limit_vnd: i64,
    }

    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct VectorRequest {
        mti: String,
        channel: String,
        amount_vnd: i64,
        international: bool,
        pin_block_verified: bool,
    }

    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct VectorExpected {
        approved: bool,
        iso_response_code: String,
        decline_reason: Option<String>,
    }

    #[test]
    fn shared_luhn_and_iso8583_vectors() {
        let raw = include_str!("../testdata/iso8583_and_luhn_vectors.v1.json");
        let vectors: Vectors = serde_json::from_str(raw).expect("valid vectors json");

        assert!(!vectors.luhn_vectors.is_empty());
        for lv in &vectors.luhn_vectors {
            assert_eq!(is_valid_luhn(&lv.pan), lv.valid, "pan={}", lv.pan);
            assert_eq!(detect_scheme(&lv.pan), lv.scheme, "scheme={}", lv.pan);
            if lv.valid {
                assert_eq!(
                    mask_card_number(&lv.pan),
                    lv.masked.as_deref().unwrap_or_default()
                );
            }
        }

        assert!(!vectors.authorization_cases.is_empty());
        for ac in &vectors.authorization_cases {
            let card = CardState {
                status: ac.card.status.clone(),
                online_payment: ac.card.online_payment,
                intl_payment: ac.card.intl_payment,
                contactless: ac.card.contactless,
                atm_withdraw: ac.card.atm_withdraw,
                available_limit_vnd: ac.card.available_limit_vnd,
            };
            let req = AuthRequest {
                pan: None,
                mti: ac.request.mti.clone(),
                channel: AuthChannel::parse_str(&ac.request.channel),
                amount_vnd: ac.request.amount_vnd,
                pin_block_verified: ac.request.pin_block_verified,
                international: ac.request.international,
            };
            let dec = evaluate_iso8583_authorization(&card, &req);
            assert_eq!(dec.approved, ac.expected.approved, "case={}", ac.id);
            assert_eq!(
                dec.iso_response_code, ac.expected.iso_response_code,
                "case={}",
                ac.id
            );
            if ac.expected.approved {
                assert!(dec.auth_code.is_some(), "case={}", ac.id);
                assert_eq!(
                    dec.available_limit_after_vnd,
                    ac.card.available_limit_vnd - ac.request.amount_vnd
                );
            } else {
                assert_eq!(
                    dec.decline_reason,
                    ac.expected.decline_reason.as_deref(),
                    "case={}",
                    ac.id
                );
            }
        }
    }

    #[test]
    fn generates_valid_luhn_pans_and_handles_edge_cases() {
        for prefix in ["428899", "970422", "479100"] {
            let pan = generate_card_number(prefix).expect("generated pan");
            assert_eq!(pan.len(), 16);
            assert!(pan.starts_with(prefix));
            assert!(is_valid_luhn(&pan));
        }
        assert!(generate_card_number("").is_err());
        assert!(generate_card_number("428899001122334").is_err());

        let base_card = CardState {
            status: "ACTIVE".to_string(),
            online_payment: true,
            intl_payment: true,
            contactless: true,
            atm_withdraw: true,
            available_limit_vnd: 1_000_000,
        };

        // ATM requires verified PIN block
        let atm_no_pin = evaluate_iso8583_authorization(
            &base_card,
            &AuthRequest {
                pan: None,
                mti: "0100".to_string(),
                channel: Some(AuthChannel::Atm),
                amount_vnd: 500_000,
                pin_block_verified: false,
                international: false,
            },
        );
        assert!(!atm_no_pin.approved);
        assert_eq!(atm_no_pin.iso_response_code, "55");
        assert_eq!(atm_no_pin.decline_reason, Some("PIN_REQUIRED"));

        // Invalid PAN fails with ISO 14
        let bad_pan = evaluate_iso8583_authorization(
            &base_card,
            &AuthRequest {
                pan: Some("4288990088996687".to_string()),
                mti: "0100".to_string(),
                channel: Some(AuthChannel::Pos),
                amount_vnd: 100_000,
                pin_block_verified: true,
                international: false,
            },
        );
        assert!(!bad_pan.approved);
        assert_eq!(bad_pan.iso_response_code, "14");
        assert_eq!(bad_pan.decline_reason, Some("INVALID_CARD_NUMBER"));
    }
}
