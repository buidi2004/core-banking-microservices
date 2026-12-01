using System.Globalization;
using ReconciliationService.Domain;

namespace ReconciliationService.Application;

public sealed class ReconciliationAppService(
    IReconciliationRepository repository,
    IReconciliationEventPublisher eventPublisher,
    IReconciliationLock? distributedLock = null,
    TimeProvider? timeProvider = null)
{
    private readonly TimeProvider _clock = timeProvider ?? TimeProvider.System;

    public async Task<object> ImportStatementAsync(
        StatementImportRequest request,
        string importedBy,
        string format = "JSON",
        CancellationToken ct = default)
    {
        var partner = PartnerCodeParser.Parse(request.PartnerCode).ToString();
        if (!DateOnly.TryParseExact(request.BusinessDate, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var businessDate))
        {
            throw new DomainValidationException("businessDate must be in yyyy-MM-dd format.");
        }

        if (request.Records is null || request.Records.Count == 0)
        {
            throw new DomainValidationException("records must not be empty.");
        }

        var now = _clock.GetUtcNow();
        var batchId = $"BATCH-{Guid.NewGuid():N}"[..18].ToUpperInvariant();
        var entities = new List<ExternalStatementRecordEntity>(request.Records.Count);

        foreach (var rec in request.Records)
        {
            if (string.IsNullOrWhiteSpace(rec.ExternalRef) || string.IsNullOrWhiteSpace(rec.TransactionId))
            {
                throw new DomainValidationException("Each statement record requires externalRef and transactionId.");
            }

            if (rec.AmountVnd < 0)
            {
                throw new DomainValidationException("amountVnd must be >= 0.");
            }

            entities.Add(new ExternalStatementRecordEntity
            {
                Id = Guid.NewGuid().ToString("N"),
                BatchId = batchId,
                PartnerCode = partner,
                BusinessDate = businessDate,
                ExternalRef = rec.ExternalRef.Trim(),
                TransactionId = rec.TransactionId.Trim(),
                AmountVnd = rec.AmountVnd,
                Currency = string.IsNullOrWhiteSpace(rec.Currency) ? "VND" : rec.Currency.Trim().ToUpperInvariant(),
                Status = string.IsNullOrWhiteSpace(rec.Status) ? "COMPLETED" : rec.Status.Trim().ToUpperInvariant(),
                SettledAt = rec.SettledAt.ToUniversalTime(),
                CreatedAt = now
            });
        }

        var batch = new StatementBatchEntity
        {
            Id = batchId,
            PartnerCode = partner,
            BusinessDate = businessDate,
            FileFormat = format,
            ImportedBy = string.IsNullOrWhiteSpace(importedBy) ? "ops" : importedBy.Trim(),
            RecordCount = entities.Count,
            CreatedAt = now
        };

        var saved = await repository.SaveStatementBatchAsync(batch, entities, ct);
        return new
        {
            batchId = saved.Id,
            partnerCode = saved.PartnerCode,
            businessDate = saved.BusinessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            recordCount = saved.RecordCount,
            fileFormat = saved.FileFormat,
            importedBy = saved.ImportedBy,
            createdAt = saved.CreatedAt.ToString("O")
        };
    }

    public async Task<ReconciliationRunEntity> TriggerRunAsync(
        TriggerReconciliationRunRequest request,
        string executedBy,
        string traceId,
        CancellationToken ct = default)
    {
        var partner = PartnerCodeParser.Parse(request.PartnerCode).ToString();
        if (!DateOnly.TryParseExact(request.BusinessDate, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var businessDate))
        {
            throw new DomainValidationException("businessDate must be in yyyy-MM-dd format.");
        }

        await using var lockHandle = distributedLock is not null
            ? await distributedLock.TryAcquireAsync($"recon:run:{partner}:{request.BusinessDate}", TimeSpan.FromSeconds(30), ct)
            : null;

        var internalsRaw = await repository.GetInternalTransactionsAsync(businessDate, ct);
        var externalsRaw = await repository.GetExternalRecordsAsync(partner, businessDate, ct);

        var internals = internalsRaw.Select(i => new InternalTransactionSnapshot(
            i.TransactionId,
            i.BusinessDate,
            i.AmountVnd,
            i.Currency,
            i.Status,
            i.LedgerPosted,
            i.JournalEntryId)).ToList();

        var externals = externalsRaw.Select(e => new ExternalStatementItem(
            e.ExternalRef,
            e.TransactionId,
            e.AmountVnd,
            e.Currency,
            e.Status,
            e.SettledAt)).ToList();

        var now = _clock.GetUtcNow();
        var match = ReconciliationMatchingEngine.Reconcile(businessDate, partner, request.DryRun, internals, externals, now);

        var runId = $"RUN-{Guid.NewGuid():N}"[..16].ToUpperInvariant();
        var runEntity = new ReconciliationRunEntity
        {
            RunId = runId,
            BusinessDate = businessDate,
            PartnerCode = partner,
            DryRun = request.DryRun,
            TotalInternalCount = match.TotalInternalCount,
            TotalExternalCount = match.TotalExternalCount,
            MatchedCount = match.MatchedCount,
            BreakCount = match.BreakCount,
            TotalMatchedAmountVnd = match.TotalMatchedAmountVnd,
            ReportSha256 = match.ReportSha256,
            ReportJson = match.ReportJson,
            ReportCsv = match.ReportCsv,
            ExecutedBy = string.IsNullOrWhiteSpace(executedBy) ? "ops" : executedBy.Trim(),
            CompletedAt = now
        };

        var breakEntities = request.DryRun
            ? []
            : match.Breaks.Select(b => new ReconciliationBreakEntity
            {
                BreakId = $"BRK-{Guid.NewGuid():N}"[..16].ToUpperInvariant(),
                RunId = runId,
                BusinessDate = businessDate,
                PartnerCode = partner,
                TransactionId = b.TransactionId,
                ExternalRef = b.ExternalRef,
                BreakType = b.BreakType,
                Severity = b.Severity,
                InternalAmountVnd = b.InternalAmountVnd,
                ExternalAmountVnd = b.ExternalAmountVnd,
                Status = BreakStatus.OPEN,
                SlaDueAt = b.SlaDueAt,
                ResolutionNote = b.Details,
                CreatedAt = now,
                UpdatedAt = now
            }).ToList();

        var savedRun = await repository.SaveRunWithBreaksAsync(runEntity, breakEntities, ct);

        var resolvedTraceId = string.IsNullOrWhiteSpace(traceId) ? Guid.NewGuid().ToString() : traceId;
        var runCompletedEnvelope = new KafkaEventEnvelope<ReconciliationRunCompletedPayload>(
            Guid.NewGuid().ToString(),
            resolvedTraceId,
            now.ToString("O"),
            "reconciliation-service",
            "banking.reconciliation.run-completed.v1",
            new ReconciliationRunCompletedPayload(
                savedRun.RunId,
                savedRun.BusinessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                savedRun.PartnerCode,
                savedRun.DryRun,
                savedRun.TotalInternalCount,
                savedRun.TotalExternalCount,
                savedRun.MatchedCount,
                savedRun.BreakCount,
                savedRun.TotalMatchedAmountVnd.ToString(CultureInfo.InvariantCulture),
                savedRun.ReportSha256,
                savedRun.CompletedAt.ToString("O")));
        await eventPublisher.PublishRunCompletedAsync(runCompletedEnvelope, ct);

        foreach (var brk in breakEntities)
        {
            var breakEnvelope = new KafkaEventEnvelope<ReconciliationBreakOpenedPayload>(
                Guid.NewGuid().ToString(),
                resolvedTraceId,
                now.ToString("O"),
                "reconciliation-service",
                "banking.reconciliation.break-opened.v1",
                new ReconciliationBreakOpenedPayload(
                    brk.BreakId,
                    brk.RunId,
                    brk.BusinessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                    brk.PartnerCode,
                    brk.TransactionId,
                    brk.ExternalRef,
                    brk.BreakType.ToString(),
                    brk.Severity.ToString(),
                    brk.InternalAmountVnd?.ToString(CultureInfo.InvariantCulture),
                    brk.ExternalAmountVnd?.ToString(CultureInfo.InvariantCulture),
                    brk.Owner,
                    brk.SlaDueAt.ToString("O")));
            await eventPublisher.PublishBreakOpenedAsync(breakEnvelope, ct);
        }

        return savedRun;
    }

    public Task<IReadOnlyList<ReconciliationRunEntity>> ListRunsAsync(CancellationToken ct = default)
        => repository.ListRunsAsync(50, ct);

    public async Task<(ReconciliationRunEntity Run, string Content, string ContentType)> GetRunReportAsync(
        string runId,
        string format,
        CancellationToken ct = default)
    {
        var run = await repository.GetRunAsync(runId, ct)
            ?? throw new KeyNotFoundException($"Reconciliation run '{runId}' not found.");

        var normalizedFormat = string.IsNullOrWhiteSpace(format) ? "json" : format.Trim().ToLowerInvariant();
        return normalizedFormat switch
        {
            "json" => (run, run.ReportJson, "application/json; charset=utf-8"),
            "csv" => (run, run.ReportCsv, "text/csv; charset=utf-8"),
            _ => throw new DomainValidationException($"Unsupported report format '{format}'. Use 'json' or 'csv'.")
        };
    }

    public Task<IReadOnlyList<ReconciliationBreakEntity>> ListBreaksAsync(
        string? status,
        string? breakType,
        CancellationToken ct = default)
        => repository.ListBreaksAsync(status, breakType, 100, ct);

    public async Task<ReconciliationBreakEntity> ResolveBreakAsync(
        string breakId,
        ResolveBreakRequest request,
        string actor,
        CancellationToken ct = default)
    {
        var entity = await repository.GetBreakAsync(breakId, ct)
            ?? throw new KeyNotFoundException($"Reconciliation break '{breakId}' not found.");

        if (!Enum.TryParse<BreakResolutionAction>(request.Action?.Trim(), ignoreCase: false, out var action)
            || !Enum.IsDefined(action))
        {
            throw new DomainValidationException($"Unsupported action '{request.Action}'. Allowed: ASSIGN, ADJUST_DRY_RUN, RESOLVE, WAIVE.");
        }

        entity.ApplyAction(action, request.Owner, request.ResolutionNote, actor, _clock.GetUtcNow());
        await repository.SaveBreakAsync(entity, ct);
        return entity;
    }

    public async Task<bool> IngestTransactionLifecycleAsync(
        string eventId,
        string transactionId,
        long amountVnd,
        string currency,
        string status,
        DateTimeOffset occurredAt,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(eventId) || string.IsNullOrWhiteSpace(transactionId))
        {
            return false;
        }

        if (!await repository.TryMarkEventProcessedAsync(eventId, "banking.payment.transaction-lifecycle.v1", _clock.GetUtcNow(), ct))
        {
            return false;
        }

        var utcOccurred = occurredAt.ToUniversalTime();
        var businessDate = DateOnly.FromDateTime(utcOccurred.UtcDateTime);
        await repository.UpsertInternalTransactionFromLifecycleAsync(
            transactionId.Trim(),
            businessDate,
            amountVnd,
            string.IsNullOrWhiteSpace(currency) ? "VND" : currency.Trim().ToUpperInvariant(),
            string.IsNullOrWhiteSpace(status) ? "COMPLETED" : status.Trim().ToUpperInvariant(),
            utcOccurred,
            ct);
        return true;
    }

    public async Task<bool> IngestLedgerJournalPostedAsync(
        string eventId,
        string transactionId,
        string journalEntryId,
        string entryDate,
        long totalAmountVnd,
        string currency,
        string entryStatus,
        DateTimeOffset postedAt,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(eventId) || string.IsNullOrWhiteSpace(transactionId))
        {
            return false;
        }

        if (!await repository.TryMarkEventProcessedAsync(eventId, "banking.ledger.journal-posted.v1", _clock.GetUtcNow(), ct))
        {
            return false;
        }

        if (!DateOnly.TryParseExact(entryDate, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var parsedDate))
        {
            parsedDate = DateOnly.FromDateTime(postedAt.UtcDateTime);
        }

        var normalizedStatus = string.Equals(entryStatus, "REVERSAL", StringComparison.OrdinalIgnoreCase) ? "REVERSAL" : "POSTED";
        if (normalizedStatus == "POSTED")
        {
            await repository.MarkInternalTransactionLedgerPostedAsync(
                transactionId.Trim(),
                journalEntryId.Trim(),
                parsedDate,
                totalAmountVnd,
                string.IsNullOrWhiteSpace(currency) ? "VND" : currency.Trim().ToUpperInvariant(),
                postedAt.ToUniversalTime(),
                ct);
        }

        return true;
    }
}