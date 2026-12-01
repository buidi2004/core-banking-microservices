using FluentAssertions;
using NSubstitute;
using ReconciliationService.Application;
using ReconciliationService.Domain;

namespace ReconciliationService.UnitTests;

public class ReconciliationAppServiceTests
{
    [Fact]
    public async Task KafkaIngestion_IsIdempotentAndHandlesOutOfOrderDelivery()
    {
        var repo = Substitute.For<IReconciliationRepository>();
        var pub = Substitute.For<IReconciliationEventPublisher>();
        var svc = new ReconciliationAppService(repo, pub);

        repo.TryMarkEventProcessedAsync("evt-ledger-1", "banking.ledger.journal-posted.v1", Arg.Any<DateTimeOffset>(), Arg.Any<CancellationToken>())
            .Returns(true, false);
        repo.TryMarkEventProcessedAsync("evt-life-1", "banking.payment.transaction-lifecycle.v1", Arg.Any<DateTimeOffset>(), Arg.Any<CancellationToken>())
            .Returns(true);

        var now = DateTimeOffset.UtcNow;

        // Out-of-order: ledger event arrives first
        var firstLedger = await svc.IngestLedgerJournalPostedAsync("evt-ledger-1", "TXN-1", "JE-1", "2026-11-30", 250_000, "VND", "POSTED", now);
        firstLedger.Should().BeTrue();
        await repo.Received(1).MarkInternalTransactionLedgerPostedAsync("TXN-1", "JE-1", new DateOnly(2026, 11, 30), 250_000, "VND", now, Arg.Any<CancellationToken>());

        // Duplicate ledger event ignored
        var dupLedger = await svc.IngestLedgerJournalPostedAsync("evt-ledger-1", "TXN-1", "JE-1", "2026-11-30", 250_000, "VND", "POSTED", now);
        dupLedger.Should().BeFalse();

        // Lifecycle event arrives second -> still accepted & updates internal status
        var life = await svc.IngestTransactionLifecycleAsync("evt-life-1", "TXN-1", 250_000, "VND", "COMPLETED", now);
        life.Should().BeTrue();
        await repo.Received(1).UpsertInternalTransactionFromLifecycleAsync("TXN-1", new DateOnly(2026, 11, 30), 250_000, "VND", "COMPLETED", now, Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task TriggerRun_DryRunDoesNotPublishBreakEvents_LiveRunPublishesBoth()
    {
        var repo = Substitute.For<IReconciliationRepository>();
        var pub = Substitute.For<IReconciliationEventPublisher>();
        var date = new DateOnly(2026, 11, 30);

        repo.GetInternalTransactionsAsync(date, Arg.Any<CancellationToken>()).Returns([
            new InternalTransactionRecordEntity
            {
                TransactionId = "TXN-1",
                BusinessDate = date,
                AmountVnd = 250_000,
                Currency = "VND",
                Status = "COMPLETED",
                LedgerPosted = true
            },
            new InternalTransactionRecordEntity
            {
                TransactionId = "TXN-2",
                BusinessDate = date,
                AmountVnd = 500_000,
                Currency = "VND",
                Status = "COMPLETED",
                LedgerPosted = true
            }
        ]);
        repo.GetExternalRecordsAsync("NAPAS_MOCK", date, Arg.Any<CancellationToken>()).Returns([
            new ExternalStatementRecordEntity
            {
                Id = "1",
                ExternalRef = "EXT-1",
                TransactionId = "TXN-1",
                PartnerCode = "NAPAS_MOCK",
                BusinessDate = date,
                AmountVnd = 250_000,
                Currency = "VND",
                Status = "COMPLETED"
            },
            new ExternalStatementRecordEntity
            {
                Id = "2",
                ExternalRef = "EXT-2",
                TransactionId = "TXN-2",
                PartnerCode = "NAPAS_MOCK",
                BusinessDate = date,
                AmountVnd = 490_000,
                Currency = "VND",
                Status = "COMPLETED"
            }
        ]);
        repo.SaveRunWithBreaksAsync(Arg.Any<ReconciliationRunEntity>(), Arg.Any<IReadOnlyList<ReconciliationBreakEntity>>(), Arg.Any<CancellationToken>())
            .Returns(ci => ci.Arg<ReconciliationRunEntity>());

        var svc = new ReconciliationAppService(repo, pub);

        var dry = await svc.TriggerRunAsync(new TriggerReconciliationRunRequest("NAPAS_MOCK", "2026-11-30", DryRun: true), "ops1", "trace-dry");
        dry.DryRun.Should().BeTrue();
        dry.BreakCount.Should().Be(1);
        await pub.Received(1).PublishRunCompletedAsync(Arg.Is<KafkaEventEnvelope<ReconciliationRunCompletedPayload>>(e => e.Payload.DryRun), Arg.Any<CancellationToken>());
        await pub.DidNotReceive().PublishBreakOpenedAsync(Arg.Any<KafkaEventEnvelope<ReconciliationBreakOpenedPayload>>(), Arg.Any<CancellationToken>());

        var live = await svc.TriggerRunAsync(new TriggerReconciliationRunRequest("NAPAS_MOCK", "2026-11-30", DryRun: false), "ops1", "trace-live");
        live.DryRun.Should().BeFalse();
        live.ReportSha256.Should().Be(dry.ReportSha256);
        await pub.Received(1).PublishBreakOpenedAsync(Arg.Is<KafkaEventEnvelope<ReconciliationBreakOpenedPayload>>(e => e.Payload.BreakType == "AMOUNT_MISMATCH"), Arg.Any<CancellationToken>());
    }
}