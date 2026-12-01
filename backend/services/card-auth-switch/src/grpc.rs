use tonic::{Request, Response, Status};

use crate::domain::{
    detect_scheme, evaluate_iso8583_authorization, generate_card_number, is_valid_luhn,
    mask_card_number, AuthChannel, AuthRequest, CardState, ENGINE_VERSION,
};

pub mod pb {
    tonic::include_proto!("card.v1");
}

use pb::card_switch_engine_service_server::CardSwitchEngineService;
use pb::{
    EvaluateAuthorizationRequest, EvaluateAuthorizationResponse, GeneratePanRequest,
    GeneratePanResponse, ValidateLuhnRequest, ValidateLuhnResponse,
};

#[derive(Debug, Default)]
pub struct SwitchGrpcService;

#[tonic::async_trait]
impl CardSwitchEngineService for SwitchGrpcService {
    async fn evaluate_authorization(
        &self,
        request: Request<EvaluateAuthorizationRequest>,
    ) -> Result<Response<EvaluateAuthorizationResponse>, Status> {
        let req = request.into_inner();
        let card = CardState {
            status: req.card_status,
            online_payment: req.online_payment,
            intl_payment: req.intl_payment,
            contactless: req.contactless,
            atm_withdraw: req.atm_withdraw,
            available_limit_vnd: req.available_limit_vnd,
        };
        let auth_req = AuthRequest {
            pan: if req.pan.trim().is_empty() {
                None
            } else {
                Some(req.pan)
            },
            mti: req.mti,
            channel: AuthChannel::from_proto(req.channel),
            amount_vnd: req.amount_vnd,
            pin_block_verified: req.pin_block_verified,
            international: req.international,
        };

        let decision = evaluate_iso8583_authorization(&card, &auth_req);
        tracing::info!(
            trace_id = %req.trace_id,
            card_id = %req.card_id,
            approved = decision.approved,
            iso_response_code = decision.iso_response_code,
            "evaluated ISO 8583 card authorization"
        );

        Ok(Response::new(EvaluateAuthorizationResponse {
            approved: decision.approved,
            iso_response_code: decision.iso_response_code.to_string(),
            auth_code: decision.auth_code.unwrap_or_default(),
            decline_reason: decision.decline_reason.unwrap_or_default().to_string(),
            available_limit_after_vnd: decision.available_limit_after_vnd,
            risk_decision: decision.risk_decision.to_string(),
            engine_version: ENGINE_VERSION.to_string(),
        }))
    }

    async fn validate_luhn(
        &self,
        request: Request<ValidateLuhnRequest>,
    ) -> Result<Response<ValidateLuhnResponse>, Status> {
        let pan = request.into_inner().pan;
        let trimmed = pan.trim();
        let valid = is_valid_luhn(trimmed);
        Ok(Response::new(ValidateLuhnResponse {
            valid,
            masked_pan: mask_card_number(trimmed),
            scheme: detect_scheme(trimmed).to_string(),
        }))
    }

    async fn generate_pan(
        &self,
        request: Request<GeneratePanRequest>,
    ) -> Result<Response<GeneratePanResponse>, Status> {
        let prefix = request.into_inner().bin_prefix;
        let pan = generate_card_number(prefix.trim())
            .map_err(|e| Status::invalid_argument(e.to_string()))?;
        let masked_pan = mask_card_number(&pan);
        Ok(Response::new(GeneratePanResponse { pan, masked_pan }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn grpc_evaluate_authorization_and_luhn() {
        let svc = SwitchGrpcService;

        let res = svc
            .evaluate_authorization(Request::new(EvaluateAuthorizationRequest {
                trace_id: "tr-1".to_string(),
                card_id: "card-1".to_string(),
                pan: "4288990012345671".to_string(),
                card_status: "ACTIVE".to_string(),
                online_payment: true,
                intl_payment: true,
                contactless: true,
                atm_withdraw: true,
                available_limit_vnd: 5_000_000,
                mti: "0100".to_string(),
                channel: 3, // ECOM
                amount_vnd: 1_200_000,
                pin_block_verified: false,
                international: false,
                stan: "000001".to_string(),
                rrn: "123456789012".to_string(),
            }))
            .await
            .expect("grpc ok")
            .into_inner();

        assert!(res.approved);
        assert_eq!(res.iso_response_code, "00");
        assert_eq!(res.available_limit_after_vnd, 3_800_000);
        assert_eq!(res.engine_version, ENGINE_VERSION);
        assert_eq!(res.auth_code.len(), 6);

        let luhn_res = svc
            .validate_luhn(Request::new(ValidateLuhnRequest {
                pan: "9704220088990019".to_string(),
            }))
            .await
            .expect("luhn ok")
            .into_inner();
        assert!(luhn_res.valid);
        assert_eq!(luhn_res.scheme, "NAPAS");
    }
}
