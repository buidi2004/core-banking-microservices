using LendingService.Application;
using LendingService.Domain;
using Microsoft.EntityFrameworkCore;

namespace LendingService.Infrastructure.Persistence;

public sealed class EfLoanRepository(LendingDbContext db) : ILoanRepository
{
    public async Task<LoanContractEntity> CreateContractAsync(LoanContractEntity contract, CancellationToken ct = default)
    {
        db.LoanContracts.Add(contract);
        await db.SaveChangesAsync(ct);
        return contract;
    }

    public async Task<LoanContractEntity?> FindContractAsync(string idOrContractNumber, string? userId, CancellationToken ct = default)
    {
        if (Guid.TryParse(idOrContractNumber, out var guid))
        {
            var byId = await db.LoanContracts.FirstOrDefaultAsync(x => x.Id == guid, ct);
            if (byId is not null && (userId is null || string.Equals(byId.UserId, userId, StringComparison.Ordinal)))
            {
                return byId;
            }
        }

        var byContract = await db.LoanContracts.FirstOrDefaultAsync(x => x.ContractNumber == idOrContractNumber, ct);
        if (byContract is not null && (userId is null || string.Equals(byContract.UserId, userId, StringComparison.Ordinal)))
        {
            return byContract;
        }

        return null;
    }

    public async Task<IReadOnlyList<LoanContractEntity>> GetPendingContractsAsync(CancellationToken ct = default)
        => await db.LoanContracts
            .Where(x => x.Status == "PENDING_APPROVAL")
            .OrderByDescending(x => x.CreatedAt)
            .ToListAsync(ct);

    public async Task<IReadOnlyList<LoanContractEntity>> GetUserContractsAsync(string userId, CancellationToken ct = default)
        => await db.LoanContracts
            .Where(x => x.UserId == userId)
            .OrderByDescending(x => x.CreatedAt)
            .ToListAsync(ct);

    public async Task<IReadOnlyList<LoanContractEntity>> GetAllContractsAsync(CancellationToken ct = default)
        => await db.LoanContracts.OrderBy(x => x.CreatedAt).ToListAsync(ct);

    public async Task<IReadOnlyList<LoanScheduleItemEntity>> GetScheduleItemsAsync(Guid contractId, CancellationToken ct = default)
        => await db.LoanScheduleItems
            .Where(x => x.LoanContractId == contractId)
            .OrderBy(x => x.TermNumber)
            .ToListAsync(ct);

    public Task<LoanScheduleItemEntity?> GetScheduleItemAsync(Guid contractId, int termNumber, CancellationToken ct = default)
        => db.LoanScheduleItems.FirstOrDefaultAsync(x => x.LoanContractId == contractId && x.TermNumber == termNumber, ct);

    public async Task SaveScheduleItemsAsync(IReadOnlyList<LoanScheduleItemEntity> items, CancellationToken ct = default)
    {
        foreach (var item in items)
        {
            var exists = await db.LoanScheduleItems.AnyAsync(x => x.Id == item.Id, ct);
            if (!exists)
            {
                db.LoanScheduleItems.Add(item);
            }
            else
            {
                db.LoanScheduleItems.Update(item);
            }
        }

        await db.SaveChangesAsync(ct);
    }

    public async Task UpdateContractAsync(LoanContractEntity contract, CancellationToken ct = default)
    {
        db.LoanContracts.Update(contract);
        await db.SaveChangesAsync(ct);
    }

    public Task<LoanIdempotencyRecordEntity?> GetIdempotencyRecordAsync(string key, CancellationToken ct = default)
        => db.LoanIdempotencyRecords.FirstOrDefaultAsync(x => x.IdempotencyKey == key, ct);

    public async Task SaveIdempotencyRecordAsync(LoanIdempotencyRecordEntity record, CancellationToken ct = default)
    {
        if (await db.LoanIdempotencyRecords.AnyAsync(x => x.IdempotencyKey == record.IdempotencyKey, ct))
        {
            return;
        }

        db.LoanIdempotencyRecords.Add(record);
        await db.SaveChangesAsync(ct);
    }

    public async Task<bool> TryMarkEventProcessedAsync(string eventId, string topic, DateTimeOffset processedAt, CancellationToken ct = default)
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

        if (await db.ProcessedEvents.AnyAsync(x => x.EventId == eventId, ct))
        {
            return false;
        }

        db.ProcessedEvents.Add(new ProcessedEventEntity { EventId = eventId, Topic = topic, ProcessedAt = processedAt });
        await db.SaveChangesAsync(ct);
        return true;
    }

    public async Task MarkPaymentLifecycleConfirmedAsync(string transactionId, string status, CancellationToken ct = default)
    {
        var contract = await db.LoanContracts.FirstOrDefaultAsync(x => x.DisbursementTxId == transactionId, ct);
        if (contract is not null)
        {
            contract.PaymentConfirmationStatus = status;
            contract.UpdatedAt = DateTimeOffset.UtcNow;
            await db.SaveChangesAsync(ct);
        }
    }

    public Task<bool> HasAccrualForDateAsync(Guid contractId, DateOnly date, CancellationToken ct = default)
        => db.LoanAccrualLogs.AnyAsync(x => x.LoanContractId == contractId && x.AccrualDate == date, ct);

    public async Task SaveAccrualLogAsync(LoanAccrualLogEntity log, CancellationToken ct = default)
    {
        db.LoanAccrualLogs.Add(log);
        await db.SaveChangesAsync(ct);
    }
}