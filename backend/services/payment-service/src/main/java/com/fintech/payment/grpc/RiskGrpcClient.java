package com.fintech.payment.grpc;

import com.fintech.contracts.risk.v1.CheckRiskRequest;
import com.fintech.contracts.risk.v1.CheckRiskResponse;
import com.fintech.contracts.risk.v1.RiskDecision;
import com.fintech.contracts.risk.v1.RiskLimitServiceGrpc;
import com.fintech.contracts.risk.v1.TransactionChannel;
import io.grpc.StatusRuntimeException;
import net.devh.boot.grpc.client.inject.GrpcClient;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * gRPC client gọi risk-limit-service (:9191) với timeout mặc định 150ms.
 */
@Component
public class RiskGrpcClient implements RiskCheckPort {

    private static final Logger log = LoggerFactory.getLogger(RiskGrpcClient.class);

    @GrpcClient("risk-limit-service")
    private RiskLimitServiceGrpc.RiskLimitServiceBlockingStub riskStub;

    @Value("${risk.timeout-ms:150}")
    private long timeoutMs = 150L;

    @Override
    public RiskCheckResult checkRisk(RiskCheckCommand cmd) {
        if (riskStub == null) {
            return RiskCheckResult.rpcFailure("Risk gRPC stub not initialized");
        }
        try {
            CheckRiskRequest req = CheckRiskRequest.newBuilder()
                    .setTransactionId(nonNull(cmd.transactionId()))
                    .setTraceId(nonNull(cmd.traceId()))
                    .setUserId(nonNull(cmd.userId()))
                    .setWalletId(nonNull(cmd.walletId()))
                    .setAmountVnd(cmd.amountVnd())
                    .setCurrency(cmd.currency() != null ? cmd.currency() : "VND")
                    .setTransactionType(nonNull(cmd.transactionType()))
                    .setChannel(mapChannel(cmd.channel()))
                    .setKycTier(cmd.kycTier() != null ? cmd.kycTier() : "TIER_2")
                    .setShadowMode(cmd.shadowMode())
                    .build();

            CheckRiskResponse resp = riskStub
                    .withDeadlineAfter(timeoutMs, TimeUnit.MILLISECONDS)
                    .checkRisk(req);

            return new RiskCheckResult(
                    mapDecision(resp.getDecision()),
                    resp.getScore(),
                    resp.getRuleVersion(),
                    resp.getReasonCodesList(),
                    resp.getDecisionId(),
                    resp.getFailOpenApplied(),
                    resp.getMessage(),
                    false
            );
        } catch (StatusRuntimeException e) {
            log.warn("gRPC CheckRisk failed txId={} status={}: {}",
                    cmd.transactionId(), e.getStatus().getCode(), e.getStatus().getDescription());
            return RiskCheckResult.rpcFailure(
                    e.getStatus().getCode() + ": " + nonNull(e.getStatus().getDescription()));
        } catch (RuntimeException e) {
            log.warn("Unexpected error calling CheckRisk txId={}: {}", cmd.transactionId(), e.getMessage());
            return RiskCheckResult.rpcFailure(e.getMessage());
        }
    }

    private static TransactionChannel mapChannel(String channel) {
        if (channel == null) {
            return TransactionChannel.TRANSACTION_CHANNEL_APP;
        }
        return switch (channel.toUpperCase()) {
            case "WEB_TELLER" -> TransactionChannel.TRANSACTION_CHANNEL_WEB_TELLER;
            case "CARD_POS" -> TransactionChannel.TRANSACTION_CHANNEL_CARD_POS;
            case "CARD_ATM" -> TransactionChannel.TRANSACTION_CHANNEL_CARD_ATM;
            case "CARD_ECOM" -> TransactionChannel.TRANSACTION_CHANNEL_CARD_ECOM;
            case "API_INTERNAL" -> TransactionChannel.TRANSACTION_CHANNEL_API_INTERNAL;
            default -> TransactionChannel.TRANSACTION_CHANNEL_APP;
        };
    }

    private static String mapDecision(RiskDecision decision) {
        return switch (decision) {
            case RISK_DECISION_APPROVE -> "APPROVE";
            case RISK_DECISION_REVIEW -> "REVIEW";
            case RISK_DECISION_BLOCK -> "BLOCK";
            default -> "BLOCK";
        };
    }

    private static String nonNull(String s) {
        return s != null ? s : "";
    }
}
