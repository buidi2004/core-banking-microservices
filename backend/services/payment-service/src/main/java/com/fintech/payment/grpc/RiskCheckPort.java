package com.fintech.payment.grpc;

import java.util.List;

/**
 * Port kiểm tra rủi ro và hạn mức trước khi thực hiện trừ/cộng tiền trong Saga.
 */
public interface RiskCheckPort {

    RiskCheckResult checkRisk(RiskCheckCommand command);

    record RiskCheckCommand(
            String transactionId,
            String traceId,
            String userId,
            String walletId,
            long amountVnd,
            String currency,
            String transactionType,
            String channel,
            String kycTier,
            boolean shadowMode
    ) {}

    record RiskCheckResult(
            String decision,
            int score,
            String ruleVersion,
            List<String> reasonCodes,
            String decisionId,
            boolean failOpenApplied,
            String message,
            boolean rpcError
    ) {
        public static RiskCheckResult rpcFailure(String message) {
            return new RiskCheckResult(
                    "BLOCK", 100, "unavailable", List.of("RISK_RPC_UNAVAILABLE"),
                    "", false, message, true);
        }
    }
}
