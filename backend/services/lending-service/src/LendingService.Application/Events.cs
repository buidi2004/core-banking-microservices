namespace LendingService.Application;

public sealed record KafkaEventEnvelope<T>(
    string EventId,
    string TraceId,
    string Timestamp,
    string ProducerService,
    string Topic,
    T Payload);

public sealed record LoanLifecycleEventPayload(
    string LoanId,
    string ContractNumber,
    string UserId,
    string WalletId,
    string EventType,
    int? TermNumber,
    string AmountVnd,
    string? PrincipalComponentVnd,
    string? InterestComponentVnd,
    string? FeeComponentVnd,
    string RemainingPrincipalVnd,
    string Currency,
    string Status,
    int? CicGroup,
    int? OverdueDays,
    string OccurredAt);