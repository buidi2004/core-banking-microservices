using LendingService.Domain;

namespace LendingService.Application;

public sealed record InternalPaymentResult(
    bool Success,
    string? TransactionId,
    string? TransactionCode,
    string? WalletId,
    long? BalanceAfter,
    string? ErrorCode,
    string? ErrorMessage);

public sealed record WalletLookupResult(
    bool Found,
    string? WalletId,
    string? UserId,
    string? Currency,
    string? Status);

public sealed record RiskAssessmentResult(
    string Decision,
    int Score,
    string RuleVersion,
    IReadOnlyList<string> ReasonCodes,
    string DecisionId,
    bool FailOpenApplied,
    string Message);

public interface ILoanRepository
{
    Task<LoanContractEntity> CreateContractAsync(LoanContractEntity contract, CancellationToken ct = default);
    Task<LoanContractEntity?> FindContractAsync(string idOrContractNumber, string? userId, CancellationToken ct = default);
    Task<IReadOnlyList<LoanContractEntity>> GetPendingContractsAsync(CancellationToken ct = default);
    Task<IReadOnlyList<LoanContractEntity>> GetUserContractsAsync(string userId, CancellationToken ct = default);
    Task<IReadOnlyList<LoanContractEntity>> GetAllContractsAsync(CancellationToken ct = default);
    Task<IReadOnlyList<LoanScheduleItemEntity>> GetScheduleItemsAsync(Guid contractId, CancellationToken ct = default);
    Task<LoanScheduleItemEntity?> GetScheduleItemAsync(Guid contractId, int termNumber, CancellationToken ct = default);
    Task SaveScheduleItemsAsync(IReadOnlyList<LoanScheduleItemEntity> items, CancellationToken ct = default);
    Task UpdateContractAsync(LoanContractEntity contract, CancellationToken ct = default);
    Task<LoanIdempotencyRecordEntity?> GetIdempotencyRecordAsync(string key, CancellationToken ct = default);
    Task SaveIdempotencyRecordAsync(LoanIdempotencyRecordEntity record, CancellationToken ct = default);
    Task<bool> TryMarkEventProcessedAsync(string eventId, string topic, DateTimeOffset processedAt, CancellationToken ct = default);
    Task MarkPaymentLifecycleConfirmedAsync(string transactionId, string status, CancellationToken ct = default);
    Task<bool> HasAccrualForDateAsync(Guid contractId, DateOnly date, CancellationToken ct = default);
    Task SaveAccrualLogAsync(LoanAccrualLogEntity log, CancellationToken ct = default);
}

public interface IPaymentInternalClient
{
    Task<WalletLookupResult> GetWalletByUserIdAsync(string userId, string traceId, CancellationToken ct = default);
    Task<InternalPaymentResult> DisburseToWalletAsync(string contractNumber, string userId, string walletId, long amountVnd, string idempotencyKey, string traceId, CancellationToken ct = default);
    Task<InternalPaymentResult> CollectRepaymentAsync(string contractNumber, string userId, string walletId, long amountVnd, long feeVnd, string repaymentType, string idempotencyKey, string traceId, string note, CancellationToken ct = default);
}

public interface IRiskAssessmentClient
{
    Task<RiskAssessmentResult> AssessLoanApplicationAsync(string transactionId, string traceId, string userId, string walletId, long amountVnd, string productType, CancellationToken ct = default);
}

public interface IPinOtpTokenValidator
{
    void ValidatePin(string userId, string pinToken);
    void ValidateOtp(string otpToken, string expectedPurpose);
}

public interface IDualRunMetricsRecorder
{
    void RecordScheduleComparison(string result, string productType);
}

public interface IDualRunScheduleComparer
{
    Task CompareApplyScheduleAsync(
        string contractNumber,
        string productType,
        decimal principalVnd,
        int termMonths,
        AmortizationScheduleResult csharpSchedule,
        string traceId,
        CancellationToken ct = default);
}

public interface ILoanEventPublisher
{
    Task PublishLoanEventAsync(string topic, string partitionKey, KafkaEventEnvelope<LoanLifecycleEventPayload> envelope, CancellationToken ct = default);
}