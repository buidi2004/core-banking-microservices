namespace ReconciliationService.Domain;

public sealed record InternalTransactionSnapshot(
    string TransactionId,
    DateOnly BusinessDate,
    long AmountVnd,
    string Currency,
    string Status,
    bool LedgerPosted,
    string? JournalEntryId = null)
{
    public bool IsCompleted =>
        string.Equals(Status, "COMPLETED", StringComparison.OrdinalIgnoreCase)
        || string.Equals(Status, "SUCCESS", StringComparison.OrdinalIgnoreCase);

    public string NormalizedStatus => IsCompleted ? "COMPLETED" : Status.Trim().ToUpperInvariant();
}

public sealed record ExternalStatementItem(
    string ExternalRef,
    string TransactionId,
    long AmountVnd,
    string Currency,
    string Status,
    DateTimeOffset SettledAt)
{
    public string NormalizedStatus =>
        string.Equals(Status, "SUCCESS", StringComparison.OrdinalIgnoreCase)
            ? "COMPLETED"
            : Status.Trim().ToUpperInvariant();
}

public sealed record ReconciliationBreakItem(
    string TransactionId,
    string? ExternalRef,
    BreakType BreakType,
    BreakSeverity Severity,
    long? InternalAmountVnd,
    long? ExternalAmountVnd,
    string Details,
    DateTimeOffset SlaDueAt);

public sealed record ReconciliationMatchResult(
    DateOnly BusinessDate,
    string PartnerCode,
    bool DryRun,
    int TotalInternalCount,
    int TotalExternalCount,
    int MatchedCount,
    int BreakCount,
    long TotalMatchedAmountVnd,
    IReadOnlyList<string> MatchedTransactionIds,
    IReadOnlyList<ReconciliationBreakItem> Breaks,
    string ReportJson,
    string ReportCsv,
    string ReportSha256);

public sealed class StatementBatchEntity
{
    public string Id { get; set; } = string.Empty;
    public string PartnerCode { get; set; } = string.Empty;
    public DateOnly BusinessDate { get; set; }
    public string FileFormat { get; set; } = "JSON";
    public string ImportedBy { get; set; } = "system";
    public int RecordCount { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}

public sealed class ExternalStatementRecordEntity
{
    public string Id { get; set; } = string.Empty;
    public string BatchId { get; set; } = string.Empty;
    public string PartnerCode { get; set; } = string.Empty;
    public DateOnly BusinessDate { get; set; }
    public string ExternalRef { get; set; } = string.Empty;
    public string TransactionId { get; set; } = string.Empty;
    public long AmountVnd { get; set; }
    public string Currency { get; set; } = "VND";
    public string Status { get; set; } = string.Empty;
    public DateTimeOffset SettledAt { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}

public sealed class InternalTransactionRecordEntity
{
    public string TransactionId { get; set; } = string.Empty;
    public DateOnly BusinessDate { get; set; }
    public long AmountVnd { get; set; }
    public string Currency { get; set; } = "VND";
    public string Status { get; set; } = string.Empty;
    public bool LedgerPosted { get; set; }
    public string? JournalEntryId { get; set; }
    public string SourceService { get; set; } = "payment-service";
    public DateTimeOffset OccurredAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
}

public sealed class ReconciliationRunEntity
{
    public string RunId { get; set; } = string.Empty;
    public DateOnly BusinessDate { get; set; }
    public string PartnerCode { get; set; } = string.Empty;
    public bool DryRun { get; set; }
    public int TotalInternalCount { get; set; }
    public int TotalExternalCount { get; set; }
    public int MatchedCount { get; set; }
    public int BreakCount { get; set; }
    public long TotalMatchedAmountVnd { get; set; }
    public string ReportSha256 { get; set; } = string.Empty;
    public string ReportJson { get; set; } = string.Empty;
    public string ReportCsv { get; set; } = string.Empty;
    public string ExecutedBy { get; set; } = "system";
    public DateTimeOffset CompletedAt { get; set; }
}

public sealed class ReconciliationBreakEntity
{
    public string BreakId { get; set; } = string.Empty;
    public string RunId { get; set; } = string.Empty;
    public DateOnly BusinessDate { get; set; }
    public string PartnerCode { get; set; } = string.Empty;
    public string? TransactionId { get; set; }
    public string? ExternalRef { get; set; }
    public BreakType BreakType { get; set; }
    public BreakSeverity Severity { get; set; }
    public long? InternalAmountVnd { get; set; }
    public long? ExternalAmountVnd { get; set; }
    public BreakStatus Status { get; set; } = BreakStatus.OPEN;
    public string? Owner { get; set; }
    public DateTimeOffset SlaDueAt { get; set; }
    public string? ResolutionNote { get; set; }
    public string? AdjustmentDryRunPreview { get; set; }
    public string? ResolvedBy { get; set; }
    public DateTimeOffset? ResolvedAt { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }

    public void ApplyAction(
        BreakResolutionAction action,
        string? owner,
        string resolutionNote,
        string actor,
        DateTimeOffset now)
    {
        if (string.IsNullOrWhiteSpace(resolutionNote))
        {
            throw new DomainValidationException("resolutionNote is required.");
        }

        if (Status is BreakStatus.RESOLVED or BreakStatus.WAIVED)
        {
            throw new DomainConflictException($"Break {BreakId} is already closed in status {Status}.");
        }

        switch (action)
        {
            case BreakResolutionAction.ASSIGN:
                if (string.IsNullOrWhiteSpace(owner))
                {
                    throw new DomainValidationException("owner is required for ASSIGN action.");
                }

                Owner = owner.Trim();
                Status = BreakStatus.ASSIGNED;
                ResolutionNote = resolutionNote.Trim();
                UpdatedAt = now;
                break;

            case BreakResolutionAction.ADJUST_DRY_RUN:
                var delta = (ExternalAmountVnd ?? 0L) - (InternalAmountVnd ?? 0L);
                AdjustmentDryRunPreview = $"DRY_RUN_ADJUSTMENT: breakType={BreakType}, internalVnd={InternalAmountVnd ?? 0L}, externalVnd={ExternalAmountVnd ?? 0L}, deltaVnd={delta}, note={resolutionNote.Trim()}";
                ResolutionNote = resolutionNote.Trim();
                if (!string.IsNullOrWhiteSpace(owner))
                {
                    Owner = owner.Trim();
                }

                UpdatedAt = now;
                break;

            case BreakResolutionAction.RESOLVE:
                Status = BreakStatus.RESOLVED;
                ResolutionNote = resolutionNote.Trim();
                ResolvedBy = string.IsNullOrWhiteSpace(actor) ? "ops" : actor.Trim();
                ResolvedAt = now;
                UpdatedAt = now;
                break;

            case BreakResolutionAction.WAIVE:
                Status = BreakStatus.WAIVED;
                ResolutionNote = resolutionNote.Trim();
                ResolvedBy = string.IsNullOrWhiteSpace(actor) ? "ops" : actor.Trim();
                ResolvedAt = now;
                UpdatedAt = now;
                break;

            default:
                throw new DomainValidationException($"Unsupported action '{action}'.");
        }
    }
}

public sealed class ProcessedEventEntity
{
    public string EventId { get; set; } = string.Empty;
    public string Topic { get; set; } = string.Empty;
    public DateTimeOffset ProcessedAt { get; set; }
}