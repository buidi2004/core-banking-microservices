using Fintech.Contracts.Risk.V1;
using Grpc.Net.Client;
using LendingService.Application;
using Microsoft.Extensions.Logging;

namespace LendingService.Infrastructure.Clients;

public sealed class RiskGrpcOptions
{
    public string Address { get; set; } = "http://localhost:9191";
    public string Mode { get; set; } = "shadow"; // off | shadow | enforce
    public int TimeoutMs { get; set; } = 150;
}

public sealed class RiskGrpcAssessmentClient(
    RiskGrpcOptions options,
    ILogger<RiskGrpcAssessmentClient> logger) : IRiskAssessmentClient, IDisposable
{
    private readonly GrpcChannel? _channel = !string.Equals(options.Mode, "off", StringComparison.OrdinalIgnoreCase)
        && !string.IsNullOrWhiteSpace(options.Address)
            ? GrpcChannel.ForAddress(options.Address)
            : null;

    public async Task<RiskAssessmentResult> AssessLoanApplicationAsync(
        string transactionId,
        string traceId,
        string userId,
        string walletId,
        long amountVnd,
        string productType,
        CancellationToken ct = default)
    {
        if (string.Equals(options.Mode, "off", StringComparison.OrdinalIgnoreCase) || _channel is null)
        {
            return new RiskAssessmentResult("APPROVE", 0, "off", [], "risk-off", true, "Risk assessment bypassed (mode=off)");
        }

        var shadow = !string.Equals(options.Mode, "enforce", StringComparison.OrdinalIgnoreCase);
        try
        {
            var client = new RiskLimitService.RiskLimitServiceClient(_channel);
            var req = new CheckRiskRequest
            {
                TransactionId = transactionId,
                TraceId = traceId,
                UserId = userId,
                WalletId = walletId,
                AmountVnd = amountVnd,
                Currency = "VND",
                TransactionType = $"LOAN_{productType}",
                Channel = TransactionChannel.App,
                KycTier = "TIER_2",
                ShadowMode = shadow
            };

            var resp = await client.CheckRiskAsync(
                req,
                deadline: DateTime.UtcNow.AddMilliseconds(Math.Max(50, options.TimeoutMs)),
                cancellationToken: ct);

            var decision = resp.Decision switch
            {
                RiskDecision.Approve => "APPROVE",
                RiskDecision.Review => "REVIEW",
                RiskDecision.Block => "BLOCK",
                _ => "BLOCK"
            };

            if (shadow && decision == "BLOCK")
            {
                logger.LogWarning("RISK_SHADOW loan underwriting would BLOCK tx={Tx} user={User} reasons={Reasons}",
                    transactionId, userId, string.Join(",", resp.ReasonCodes));
                decision = "REVIEW";
            }

            return new RiskAssessmentResult(
                decision,
                resp.Score,
                resp.RuleVersion,
                resp.ReasonCodes.ToList(),
                resp.DecisionId,
                resp.FailOpenApplied,
                resp.Message);
        }
        catch (Exception ex)
        {
            if (shadow)
            {
                logger.LogWarning(ex, "RISK_SHADOW gRPC fallback to APPROVE for loan {Tx}", transactionId);
                return new RiskAssessmentResult("APPROVE", 0, "shadow-fallback", [], "shadow-err", true, ex.Message);
            }

            return new RiskAssessmentResult("BLOCK", 1000, "fail-closed", ["RISK_UNAVAILABLE"], "rpc-err", false, $"Kiểm tra rủi ro thất bại: {ex.Message}");
        }
    }

    public void Dispose()
    {
        _channel?.Dispose();
    }
}