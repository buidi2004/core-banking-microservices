use tonic::{Request, Response, Status};

use crate::app::{
    AppState, GenerateOtpRequest, SignPayloadRequest as AppSignReq, SignReceiptHttpRequest,
    VerifyOtpRequest,
};
use crate::crypto::{sha256_hex, verify_ed25519};

pub mod pb {
    tonic::include_proto!("crypto.v1");
}

use pb::crypto_signing_service_server::CryptoSigningService;
use pb::{
    GenerateSmartOtpRequest, GenerateSmartOtpResponse, SignPayloadRequest, SignPayloadResponse,
    SignReceiptRequest, SignReceiptResponse, VerifySignatureRequest, VerifySignatureResponse,
    VerifySmartOtpRequest, VerifySmartOtpResponse,
};

#[derive(Clone)]
pub struct CryptoGrpcServer {
    pub state: AppState,
}

#[tonic::async_trait]
impl CryptoSigningService for CryptoGrpcServer {
    async fn generate_smart_otp(
        &self,
        request: Request<GenerateSmartOtpRequest>,
    ) -> Result<Response<GenerateSmartOtpResponse>, Status> {
        let req = request.into_inner();
        match self
            .state
            .generate_smart_otp(
                &req.user_id,
                GenerateOtpRequest {
                    smart_otp_pin: Some(req.smart_otp_pin),
                    transaction_challenge: Some(req.transaction_challenge),
                    biometric_verified: Some(req.biometric_verified),
                },
            )
            .await
        {
            Ok(val) => Ok(Response::new(GenerateSmartOtpResponse {
                success: true,
                otp_code: val["otpCode"].as_str().unwrap_or("").to_string(),
                remaining_seconds: val["remainingSeconds"].as_i64().unwrap_or(30) as i32,
                server_epoch_ms: val["serverEpochMs"].as_i64().unwrap_or(0),
                challenge_id: val["challengeId"].as_str().unwrap_or("").to_string(),
                error_code: String::new(),
                message: "OK".to_string(),
            })),
            Err((_status, code, msg)) => Ok(Response::new(GenerateSmartOtpResponse {
                success: false,
                otp_code: String::new(),
                remaining_seconds: 0,
                server_epoch_ms: 0,
                challenge_id: String::new(),
                error_code: code.to_string(),
                message: msg,
            })),
        }
    }

    async fn verify_smart_otp(
        &self,
        request: Request<VerifySmartOtpRequest>,
    ) -> Result<Response<VerifySmartOtpResponse>, Status> {
        let req = request.into_inner();
        match self
            .state
            .verify_smart_otp(
                &req.user_id,
                VerifyOtpRequest {
                    otp_code: req.otp_code,
                    transaction_challenge: Some(req.transaction_challenge),
                },
            )
            .await
        {
            Ok(val) => Ok(Response::new(VerifySmartOtpResponse {
                valid: true,
                error_code: String::new(),
                message: "Verified".to_string(),
                verified_token: val["verifiedToken"].as_str().unwrap_or("").to_string(),
            })),
            Err((_status, code, msg)) => Ok(Response::new(VerifySmartOtpResponse {
                valid: false,
                error_code: code.to_string(),
                message: msg,
                verified_token: String::new(),
            })),
        }
    }

    async fn sign_payload(
        &self,
        request: Request<SignPayloadRequest>,
    ) -> Result<Response<SignPayloadResponse>, Status> {
        let req = request.into_inner();
        match self
            .state
            .sign_payload(
                &req.user_id,
                AppSignReq {
                    entity_type: Some(req.entity_type),
                    entity_id: Some(req.entity_id),
                    title: None,
                    payload_text: req.payload_text,
                    amount_vnd: Some(req.amount_vnd),
                },
            )
            .await
        {
            Ok(entry) => Ok(Response::new(SignPayloadResponse {
                success: true,
                log_id: entry.id,
                algorithm: entry.algorithm,
                payload_sha256: entry.payload_sha256,
                signature_base64: entry.signature_base64,
                certificate_serial: entry.certificate_serial,
                signed_at: entry.signed_at.to_rfc3339(),
                message: "Signed".to_string(),
            })),
            Err((_status, _code, msg)) => Err(Status::failed_precondition(msg)),
        }
    }

    async fn verify_signature(
        &self,
        request: Request<VerifySignatureRequest>,
    ) -> Result<Response<VerifySignatureResponse>, Status> {
        let req = request.into_inner();
        let digest = sha256_hex(req.payload_text.as_bytes());
        let valid = verify_ed25519(
            &req.public_key_base64,
            req.payload_text.as_bytes(),
            &req.signature_base64,
        );
        Ok(Response::new(VerifySignatureResponse {
            valid,
            payload_sha256: digest,
            algorithm: "Ed25519-SHA256".to_string(),
            message: if valid { "VALID" } else { "INVALID" }.to_string(),
        }))
    }

    async fn sign_transaction_receipt(
        &self,
        request: Request<SignReceiptRequest>,
    ) -> Result<Response<SignReceiptResponse>, Status> {
        let req = request.into_inner();
        match self
            .state
            .sign_receipt(
                &req.user_id,
                &req.transaction_id,
                SignReceiptHttpRequest {
                    transaction_code: Some(req.transaction_code),
                    amount_vnd: Some(req.amount_vnd),
                    currency: Some(req.currency),
                    tx_type: Some(req.tx_type),
                    source_wallet_id: Some(req.source_wallet_id),
                    target_wallet_id: Some(req.target_wallet_id),
                    note: Some(req.note),
                    occurred_at: Some(req.occurred_at),
                    signer_name: None,
                },
            )
            .await
        {
            Ok((log, pdf)) => Ok(Response::new(SignReceiptResponse {
                success: true,
                log_id: log.id,
                payload_sha256: log.payload_sha256,
                signature_base64: log.signature_base64,
                certificate_serial: log.certificate_serial,
                signed_pdf: pdf,
            })),
            Err((_status, _code, msg)) => Err(Status::internal(msg)),
        }
    }
}
