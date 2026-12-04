use axum::body::Body;
use axum::http::{Request, StatusCode};
use http_body_util::BodyExt;
use serde_json::{json, Value};
use tower::ServiceExt;

use crypto_signing_otp_service::app::{build_router, ActivateRequest, AppState};
use crypto_signing_otp_service::crypto::{
    compute_ocra_totp, generate_ed25519_keypair, render_signed_receipt_pdf, sign_ed25519,
    verify_ed25519, ReceiptData,
};
use crypto_signing_otp_service::grpc::pb::crypto_signing_service_server::CryptoSigningService;
use crypto_signing_otp_service::grpc::pb::{
    GenerateSmartOtpRequest, SignPayloadRequest, SignReceiptRequest, VerifySignatureRequest,
    VerifySmartOtpRequest,
};
use crypto_signing_otp_service::grpc::CryptoGrpcServer;

#[test]
fn totp_and_ocra_generation_is_deterministic_and_6_digits() {
    let secret = b"SENHONG_SMART_OTP_TEST_SECRET_32B";
    let epoch_sec = 1_765_000_005_u64;
    let res1 = compute_ocra_totp(secret, epoch_sec, Some("TX-1001")).unwrap();
    let res2 = compute_ocra_totp(secret, epoch_sec, Some("TX-1001")).unwrap();
    let res_diff_tx = compute_ocra_totp(secret, epoch_sec, Some("TX-1002")).unwrap();

    assert_eq!(res1.code.len(), 6);
    assert!(res1.code.chars().all(|c| c.is_ascii_digit()));
    assert_eq!(res1.code, res2.code);
    assert_ne!(res1.code, res_diff_tx.code);
    assert!((1..=30).contains(&res1.remaining_seconds));
}

#[test]
fn ed25519_sign_verify_and_signed_pdf_detects_tampering() {
    let (sk, pk) = generate_ed25519_keypair();
    let canonical = "TX|c0001|1500000|VND|TRANSFER";
    let sig = sign_ed25519(&sk, canonical.as_bytes());
    assert!(verify_ed25519(&pk, canonical.as_bytes(), &sig));
    assert!(!verify_ed25519(&pk, b"TX|c0001|9500000|VND|TRANSFER", &sig));

    let pdf_bytes = render_signed_receipt_pdf(&ReceiptData {
        transaction_id: "c0001".to_string(),
        transaction_code: "TX-2026-0001".to_string(),
        amount_vnd: 1_500_000,
        currency: "VND".to_string(),
        tx_type: "TRANSFER".to_string(),
        source_wallet_id: "w-src".to_string(),
        target_wallet_id: "w-dst".to_string(),
        note: "Thanh toan".to_string(),
        occurred_at: "2026-12-04T01:20:00Z".to_string(),
        certificate_serial: "SHB-PKI-2026-0001".to_string(),
        payload_sha256: "abc123".to_string(),
        signature_base64: sig,
    });
    let pdf_text = String::from_utf8_lossy(&pdf_bytes);
    assert!(pdf_bytes.starts_with(b"%PDF-1.4"));
    assert!(pdf_text.contains("TX-2026-0001"));
    assert!(pdf_text.contains("SHB-PKI-2026-0001"));
    assert!(pdf_text.contains("%%EOF"));
}

#[tokio::test]
async fn http_smart_otp_lifecycle_and_replay_protection() {
    let state = AppState::in_memory("test-internal-key", "test-master-key-32-bytes-minimum!!");
    let app = build_router(state);

    // 1. Healthz
    let res = app
        .clone()
        .oneshot(Request::builder().uri("/healthz").body(Body::empty()).unwrap())
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);

    // 2. Missing X-User-Id -> 401
    let res = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/api/v1/crypto/smart-otp/status")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::UNAUTHORIZED);

    // 3. Activate Smart OTP with 6-digit PIN
    let activate_req = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/smart-otp/activate")
        .header("content-type", "application/json")
        .header("x-user-id", "u-rust-1")
        .body(Body::from(
            json!({
                "deviceId": "dev-pixel-9",
                "deviceName": "Pixel 9 Pro",
                "smartOtpPin": "135790",
                "biometricBinding": true,
                "signerName": "NGUYEN VAN AN"
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(activate_req).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let body = res.into_body().collect().await.unwrap().to_bytes();
    let parsed: Value = serde_json::from_slice(&body).unwrap();
    assert_eq!(parsed["data"]["activated"], true);
    assert!(!parsed["data"]["certificateSerial"].as_str().unwrap().is_empty());

    // 4. Generate Smart OTP with wrong PIN -> 403
    let bad_gen = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/smart-otp/generate")
        .header("content-type", "application/json")
        .header("x-user-id", "u-rust-1")
        .body(Body::from(
            json!({
                "smartOtpPin": "000000",
                "transactionChallenge": "TRANSFER|500000"
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(bad_gen).await.unwrap();
    assert_eq!(res.status(), StatusCode::FORBIDDEN);

    // 5. Generate Smart OTP with right PIN -> 200 & 6 digits
    let ok_gen = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/smart-otp/generate")
        .header("content-type", "application/json")
        .header("x-user-id", "u-rust-1")
        .body(Body::from(
            json!({
                "smartOtpPin": "135790",
                "transactionChallenge": "TRANSFER|500000"
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(ok_gen).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let body = res.into_body().collect().await.unwrap().to_bytes();
    let gen_json: Value = serde_json::from_slice(&body).unwrap();
    let otp = gen_json["data"]["otpCode"].as_str().unwrap().to_string();
    assert_eq!(otp.len(), 6);

    // 6. Verify once -> valid=true; Verify second time (replay) -> 409 / valid=false
    let verify1 = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/smart-otp/verify")
        .header("content-type", "application/json")
        .header("x-user-id", "u-rust-1")
        .body(Body::from(
            json!({
                "otpCode": otp,
                "transactionChallenge": "TRANSFER|500000"
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(verify1).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let v1_json: Value = serde_json::from_slice(&res.into_body().collect().await.unwrap().to_bytes()).unwrap();
    assert_eq!(v1_json["data"]["valid"], true);

    let verify_replay = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/smart-otp/verify")
        .header("content-type", "application/json")
        .header("x-user-id", "u-rust-1")
        .body(Body::from(
            json!({
                "otpCode": otp,
                "transactionChallenge": "TRANSFER|500000"
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(verify_replay).await.unwrap();
    assert_eq!(res.status(), StatusCode::CONFLICT);

    // 7. PKI sign + verify + persisted logs
    let sign_req = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/pki/sign")
        .header("content-type", "application/json")
        .header("x-user-id", "u-rust-1")
        .body(Body::from(
            json!({
                "entityType": "TRANSACTION",
                "entityId": "tx-9001",
                "payloadText": "Chuyen tien 15,000,000 VND toi 0909876543",
                "amountVnd": 15000000
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(sign_req).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let sign_json: Value = serde_json::from_slice(&res.into_body().collect().await.unwrap().to_bytes()).unwrap();
    let sig_b64 = sign_json["data"]["signatureBase64"].as_str().unwrap();
    let pub_b64 = sign_json["data"]["publicKeyBase64"].as_str().unwrap();

    let verify_sig_req = Request::builder()
        .method("POST")
        .uri("/api/v1/crypto/pki/verify")
        .header("content-type", "application/json")
        .body(Body::from(
            json!({
                "payloadText": "Chuyen tien 15,000,000 VND toi 0909876543",
                "signatureBase64": sig_b64,
                "publicKeyBase64": pub_b64
            })
            .to_string(),
        ))
        .unwrap();
    let res = app.clone().oneshot(verify_sig_req).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let vs_json: Value = serde_json::from_slice(&res.into_body().collect().await.unwrap().to_bytes()).unwrap();
    assert_eq!(vs_json["data"]["valid"], true);

    let logs_req = Request::builder()
        .uri("/api/v1/crypto/pki/logs")
        .header("x-user-id", "u-rust-1")
        .body(Body::empty())
        .unwrap();
    let res = app.clone().oneshot(logs_req).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let logs_json: Value = serde_json::from_slice(&res.into_body().collect().await.unwrap().to_bytes()).unwrap();
    assert!(!logs_json["data"].as_array().unwrap().is_empty());

    // 8. Signed Electronic Receipt PDF endpoint returns valid %PDF-1.4 bytes + creates log
    let pdf_req = Request::builder()
        .uri("/api/v1/crypto/receipts/tx-pdf-888/signed.pdf")
        .header("x-user-id", "u-rust-1")
        .body(Body::empty())
        .unwrap();
    let res = app.clone().oneshot(pdf_req).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let pdf_bytes = res.into_body().collect().await.unwrap().to_bytes();
    assert!(pdf_bytes.starts_with(b"%PDF-1.4"));
    assert!(String::from_utf8_lossy(&pdf_bytes).contains("%%EOF"));
}

#[tokio::test]
async fn grpc_service_handles_smart_otp_pki_and_signed_receipt() {
    let state = AppState::in_memory("test-internal-key", "test-master-key-32-bytes-minimum!!");
    let enrolled = state
        .activate_user(
            "u-grpc-1",
            ActivateRequest {
                device_id: Some("dev-grpc-1".to_string()),
                device_name: Some("Sen Hong gRPC Client".to_string()),
                smart_otp_pin: "246810".to_string(),
                biometric_binding: Some(true),
                signer_name: Some("TRAN THI GRPC".to_string()),
            },
        )
        .await
        .unwrap();
    let pub_b64 = enrolled["publicKeyBase64"].as_str().unwrap().to_string();

    let svc = CryptoGrpcServer { state };

    let gen_res = svc
        .generate_smart_otp(tonic::Request::new(GenerateSmartOtpRequest {
            user_id: "u-grpc-1".to_string(),
            device_id: "dev-grpc-1".to_string(),
            smart_otp_pin: "246810".to_string(),
            transaction_challenge: "GRPC-TX-01".to_string(),
            biometric_verified: false,
        }))
        .await
        .unwrap()
        .into_inner();
    assert!(gen_res.success);
    assert_eq!(gen_res.otp_code.len(), 6);

    let v1 = svc
        .verify_smart_otp(tonic::Request::new(VerifySmartOtpRequest {
            user_id: "u-grpc-1".to_string(),
            otp_code: gen_res.otp_code.clone(),
            transaction_challenge: "GRPC-TX-01".to_string(),
            challenge_id: gen_res.challenge_id.clone(),
        }))
        .await
        .unwrap()
        .into_inner();
    assert!(v1.valid);

    let replay = svc
        .verify_smart_otp(tonic::Request::new(VerifySmartOtpRequest {
            user_id: "u-grpc-1".to_string(),
            otp_code: gen_res.otp_code.clone(),
            transaction_challenge: "GRPC-TX-01".to_string(),
            challenge_id: gen_res.challenge_id,
        }))
        .await
        .unwrap()
        .into_inner();
    assert!(!replay.valid);
    assert_eq!(replay.error_code, "OTP_ALREADY_USED");

    let signed = svc
        .sign_payload(tonic::Request::new(SignPayloadRequest {
            user_id: "u-grpc-1".to_string(),
            entity_type: "SAVINGS".to_string(),
            entity_id: "sav-grpc-1".to_string(),
            payload_text: "SHB|SAV|5000000".to_string(),
            amount_vnd: 5_000_000,
            smart_otp_code: gen_res.otp_code,
        }))
        .await
        .unwrap()
        .into_inner();
    assert!(signed.success);

    let verified = svc
        .verify_signature(tonic::Request::new(VerifySignatureRequest {
            payload_text: "SHB|SAV|5000000".to_string(),
            signature_base64: signed.signature_base64,
            public_key_base64: pub_b64,
            certificate_serial: signed.certificate_serial,
        }))
        .await
        .unwrap()
        .into_inner();
    assert!(verified.valid);

    let receipt = svc
        .sign_transaction_receipt(tonic::Request::new(SignReceiptRequest {
            user_id: "u-grpc-1".to_string(),
            transaction_id: "tx-grpc-pdf-1".to_string(),
            transaction_code: "SHB-GRPC-PDF".to_string(),
            amount_vnd: 900_000,
            currency: "VND".to_string(),
            tx_type: "TRANSFER".to_string(),
            source_wallet_id: "wal-1".to_string(),
            target_wallet_id: "wal-2".to_string(),
            note: "gRPC PDF receipt".to_string(),
            occurred_at: "2026-12-04T05:00:00Z".to_string(),
        }))
        .await
        .unwrap()
        .into_inner();
    assert!(receipt.success);
    assert!(receipt.signed_pdf.starts_with(b"%PDF-1.4"));
}
