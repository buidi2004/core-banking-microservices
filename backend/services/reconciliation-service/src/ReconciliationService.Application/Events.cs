namespace ReconciliationService.Application;

public sealed record KafkaEventEnvelope<T>(
    string EventId,
    string TraceId,
    string Timestamp,
    string ProducerService,
    string Topic,
    T Payload);

public sealed record ReconciliationRunCompletedPayload(
    string RunId,
    string BusinessDate,
    string PartnerCode,
    bool DryRun,
    int TotalInternalCount,
    int TotalExternalCount,
    int MatchedCount,
    int BreakCount,
    string TotalMatchedAmountVnd,
    string ReportSha256,
    string CompletedAt);

public sealed record ReconciliationBreakOpenedPayload(
    string BreakId,
    string RunId,
    string BusinessDate,
    string PartnerCode,
    string? TransactionId,
    string? ExternalRef,
    string BreakType,
    string Severity,
    string? InternalAmountVnd,
    string? ExternalAmountVnd,
    string? Owner,
    string SlaDueAt);