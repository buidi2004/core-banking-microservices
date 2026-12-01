using Microsoft.EntityFrameworkCore;
using ReconciliationService.Application;
using ReconciliationService.Domain;

namespace ReconciliationService.Infrastructure.Persistence;

public sealed class EfReconciliationRepository(ReconciliationDbContext db) : IReconciliationRepository
{
    public async Task<bool> TryMarkEventProcessedAsync(
        string eventId,
        string topic,
        DateTimeOffset processedAt,
        CancellationToken ct = default)
    {
        if (db.Database.IsNpgsql())
        {
            var rows = await db.Database.ExecuteSqlInterpolatedAsync(
                $"""
                 INSERT INTO processed_events (event_id, topic, processed_at)
                 VALUES ({eventId}, {topic}, {processedAt})
                 ON CONFLICT (event_id) DO NOTHING
                 """,
                ct);
            return rows > 0;
        }

        if (await db.ProcessedEvents.AnyAsync(e => e.EventId == eventId, ct))
        {
            return false;
        }

        db.ProcessedEvents.Add(new ProcessedEventEntity
        {
            EventId = eventId,
            Topic = topic,
            ProcessedAt = processedAt
        });
        await db.SaveChangesAsync(ct);
        return true;
    }

    public async Task UpsertInternalTransactionFromLifecycleAsync(
        string transactionId,
        DateOnly businessDate,
        long amountVnd,
        string currency,
        string status,
        DateTimeOffset occurredAt,
        CancellationToken ct = default)
    {
        var existing = await db.InternalTransactionRecords
            .FirstOrDefaultAsync(x => x.TransactionId == transactionId, ct);

        if (existing is null)
        {
            db.InternalTransactionRecords.Add(new InternalTransactionRecordEntity
            {
                TransactionId = transactionId,
                BusinessDate = businessDate,
                AmountVnd = amountVnd,
                Currency = currency,
                Status = status,
                LedgerPosted = false,
                SourceService = "payment-service",
                OccurredAt = occurredAt,
                UpdatedAt = DateTimeOffset.UtcNow
            });
        }
        else
        {
            existing.BusinessDate = businessDate;
            existing.AmountVnd = amountVnd;
            existing.Currency = currency;
            existing.Status = status;
            existing.OccurredAt = occurredAt;
            existing.UpdatedAt = DateTimeOffset.UtcNow;
        }

        await db.SaveChangesAsync(ct);
    }

    public async Task MarkInternalTransactionLedgerPostedAsync(
        string transactionId,
        string journalEntryId,
        DateOnly entryDate,
        long totalAmountVnd,
        string currency,
        DateTimeOffset postedAt,
        CancellationToken ct = default)
    {
        var existing = await db.InternalTransactionRecords
            .FirstOrDefaultAsync(x => x.TransactionId == transactionId, ct);

        if (existing is null)
        {
            db.InternalTransactionRecords.Add(new InternalTransactionRecordEntity
            {
                TransactionId = transactionId,
                BusinessDate = entryDate,
                AmountVnd = totalAmountVnd,
                Currency = currency,
                Status = "COMPLETED",
                LedgerPosted = true,
                JournalEntryId = journalEntryId,
                SourceService = "ledger-service",
                OccurredAt = postedAt,
                UpdatedAt = DateTimeOffset.UtcNow
            });
        }
        else
        {
            existing.LedgerPosted = true;
            existing.JournalEntryId = journalEntryId;
            existing.UpdatedAt = DateTimeOffset.UtcNow;
        }

        await db.SaveChangesAsync(ct);
    }

    public async Task<StatementBatchEntity> SaveStatementBatchAsync(
        StatementBatchEntity batch,
        IReadOnlyList<ExternalStatementRecordEntity> records,
        CancellationToken ct = default)
    {
        db.StatementBatches.Add(batch);
        foreach (var rec in records)
        {
            var existing = await db.ExternalStatementRecords.FirstOrDefaultAsync(
                x => x.PartnerCode == rec.PartnerCode
                    && x.BusinessDate == rec.BusinessDate
                    && x.ExternalRef == rec.ExternalRef,
                ct);
            if (existing is null)
            {
                db.ExternalStatementRecords.Add(rec);
            }
            else
            {
                existing.BatchId = batch.Id;
                existing.TransactionId = rec.TransactionId;
                existing.AmountVnd = rec.AmountVnd;
                existing.Currency = rec.Currency;
                existing.Status = rec.Status;
                existing.SettledAt = rec.SettledAt;
            }
        }

        await db.SaveChangesAsync(ct);
        return batch;
    }

    public async Task<IReadOnlyList<InternalTransactionRecordEntity>> GetInternalTransactionsAsync(
        DateOnly businessDate,
        CancellationToken ct = default)
        => await db.InternalTransactionRecords
            .Where(x => x.BusinessDate == businessDate)
            .OrderBy(x => x.TransactionId)
            .ToListAsync(ct);

    public async Task<IReadOnlyList<ExternalStatementRecordEntity>> GetExternalRecordsAsync(
        string partnerCode,
        DateOnly businessDate,
        CancellationToken ct = default)
        => await db.ExternalStatementRecords
            .Where(x => x.PartnerCode == partnerCode && x.BusinessDate == businessDate)
            .OrderBy(x => x.TransactionId)
            .ThenBy(x => x.ExternalRef)
            .ToListAsync(ct);

    public async Task<ReconciliationRunEntity> SaveRunWithBreaksAsync(
        ReconciliationRunEntity run,
        IReadOnlyList<ReconciliationBreakEntity> breaks,
        CancellationToken ct = default)
    {
        db.ReconciliationRuns.Add(run);
        if (breaks.Count > 0)
        {
            db.ReconciliationBreaks.AddRange(breaks);
        }

        await db.SaveChangesAsync(ct);
        return run;
    }

    public async Task<IReadOnlyList<ReconciliationRunEntity>> ListRunsAsync(int limit = 50, CancellationToken ct = default)
        => await db.ReconciliationRuns
            .OrderByDescending(x => x.CompletedAt)
            .Take(limit)
            .ToListAsync(ct);

    public Task<ReconciliationRunEntity?> GetRunAsync(string runId, CancellationToken ct = default)
        => db.ReconciliationRuns.FirstOrDefaultAsync(x => x.RunId == runId, ct);

    public async Task<IReadOnlyList<ReconciliationBreakEntity>> ListBreaksAsync(
        string? status,
        string? breakType,
        int limit = 100,
        CancellationToken ct = default)
    {
        var query = db.ReconciliationBreaks.AsQueryable();

        if (!string.IsNullOrWhiteSpace(status)
            && Enum.TryParse<BreakStatus>(status.Trim(), ignoreCase: true, out var parsedStatus))
        {
            query = query.Where(x => x.Status == parsedStatus);
        }

        if (!string.IsNullOrWhiteSpace(breakType)
            && Enum.TryParse<BreakType>(breakType.Trim(), ignoreCase: true, out var parsedType))
        {
            query = query.Where(x => x.BreakType == parsedType);
        }

        return await query
            .OrderByDescending(x => x.CreatedAt)
            .Take(limit)
            .ToListAsync(ct);
    }

    public Task<ReconciliationBreakEntity?> GetBreakAsync(string breakId, CancellationToken ct = default)
        => db.ReconciliationBreaks.FirstOrDefaultAsync(x => x.BreakId == breakId, ct);

    public async Task SaveBreakAsync(ReconciliationBreakEntity breakEntity, CancellationToken ct = default)
    {
        db.ReconciliationBreaks.Update(breakEntity);
        await db.SaveChangesAsync(ct);
    }
}