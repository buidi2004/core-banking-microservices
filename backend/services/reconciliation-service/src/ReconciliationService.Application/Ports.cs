using ReconciliationService.Domain;

namespace ReconciliationService.Application;

public sealed record StatementRecordInput(
    string ExternalRef,
    string TransactionId,
    long AmountVnd,
    string Currency,
    string Status,
    DateTimeOffset SettledAt);

public sealed record StatementImportRequest(
    string PartnerCode,
    string BusinessDate,
    IReadOnlyList<StatementRecordInput> Records);

public sealed record TriggerReconciliationRunRequest(
    string PartnerCode,
    string BusinessDate,
    bool DryRun = true);

public sealed record ResolveBreakRequest(
    string Action,
    string? Owner,
    string ResolutionNote);

public interface IReconciliationRepository
{
    Task<bool> TryMarkEventProcessedAsync(string eventId, string topic, DateTimeOffset processedAt, CancellationToken ct = default);
    Task UpsertInternalTransactionFromLifecycleAsync(string transactionId, DateOnly businessDate, long amountVnd, string currency, string status, DateTimeOffset occurredAt, CancellationToken ct = default);
    Task MarkInternalTransactionLedgerPostedAsync(string transactionId, string journalEntryId, DateOnly entryDate, long totalAmountVnd, string currency, DateTimeOffset postedAt, CancellationToken ct = default);
    Task<StatementBatchEntity> SaveStatementBatchAsync(StatementBatchEntity batch, IReadOnlyList<ExternalStatementRecordEntity> records, CancellationToken ct = default);
    Task<IReadOnlyList<InternalTransactionRecordEntity>> GetInternalTransactionsAsync(DateOnly businessDate, CancellationToken ct = default);
    Task<IReadOnlyList<ExternalStatementRecordEntity>> GetExternalRecordsAsync(string partnerCode, DateOnly businessDate, CancellationToken ct = default);
    Task<ReconciliationRunEntity> SaveRunWithBreaksAsync(ReconciliationRunEntity run, IReadOnlyList<ReconciliationBreakEntity> breaks, CancellationToken ct = default);
    Task<IReadOnlyList<ReconciliationRunEntity>> ListRunsAsync(int limit = 50, CancellationToken ct = default);
    Task<ReconciliationRunEntity?> GetRunAsync(string runId, CancellationToken ct = default);
    Task<IReadOnlyList<ReconciliationBreakEntity>> ListBreaksAsync(string? status, string? breakType, int limit = 100, CancellationToken ct = default);
    Task<ReconciliationBreakEntity?> GetBreakAsync(string breakId, CancellationToken ct = default);
    Task SaveBreakAsync(ReconciliationBreakEntity breakEntity, CancellationToken ct = default);
}

public interface IReconciliationEventPublisher
{
    Task PublishRunCompletedAsync(KafkaEventEnvelope<ReconciliationRunCompletedPayload> envelope, CancellationToken ct = default);
    Task PublishBreakOpenedAsync(KafkaEventEnvelope<ReconciliationBreakOpenedPayload> envelope, CancellationToken ct = default);
}

public interface IReconciliationLock
{
    Task<IAsyncDisposable?> TryAcquireAsync(string key, TimeSpan ttl, CancellationToken ct = default);
}