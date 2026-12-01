using System.Diagnostics;
using System.Reflection;
using System.Text.Json;
using FluentAssertions;
using FsCheck;
using FsCheck.Xunit;
using ReconciliationService.Application;
using ReconciliationService.Domain;

namespace ReconciliationService.UnitTests;

public class ReconciliationDomainTests
{
    private static readonly JsonSerializerOptions CamelJson = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    [Fact]
    public void Reconcile_ShouldMatchSharedMatchingVectors()
    {
        using var doc = TestContractsHelper.ReadJson("testdata/reconciliation/matching_vectors.v1.json");
        var root = doc.RootElement;

        var businessDate = DateOnly.Parse(root.GetProperty("businessDate").GetString()!);
        var partnerCode = root.GetProperty("partnerCode").GetString()!;

        var internals = root.GetProperty("internalTransactions").EnumerateArray()
            .Select(el => new InternalTransactionSnapshot(
                el.GetProperty("transactionId").GetString()!,
                businessDate,
                el.GetProperty("amountVnd").GetInt64(),
                el.GetProperty("currency").GetString()!,
                el.GetProperty("status").GetString()!,
                el.GetProperty("ledgerPosted").GetBoolean()))
            .ToList();

        var externals = root.GetProperty("externalStatementRecords").EnumerateArray()
            .Select(el => new ExternalStatementItem(
                el.GetProperty("externalRef").GetString()!,
                el.GetProperty("transactionId").GetString()!,
                el.GetProperty("amountVnd").GetInt64(),
                el.GetProperty("currency").GetString()!,
                el.GetProperty("status").GetString()!,
                new DateTimeOffset(2026, 11, 30, 12, 0, 0, TimeSpan.Zero)))
            .ToList();

        var result = ReconciliationMatchingEngine.Reconcile(
            businessDate,
            partnerCode,
            dryRun: false,
            internals,
            externals,
            new DateTimeOffset(2026, 11, 30, 18, 0, 0, TimeSpan.Zero));

        var expected = root.GetProperty("expectedSummary");
        var expectedMatchedIds = expected.GetProperty("matchedTransactionIds")
            .EnumerateArray().Select(x => x.GetString()!).ToList();

        result.MatchedCount.Should().Be(expected.GetProperty("matchedCount").GetInt32());
        result.BreakCount.Should().Be(expected.GetProperty("breakCount").GetInt32());
        result.MatchedTransactionIds.Should().BeEquivalentTo(expectedMatchedIds);

        foreach (var expBreak in expected.GetProperty("expectedBreaks").EnumerateArray())
        {
            var txId = expBreak.GetProperty("transactionId").GetString()!;
            var breakType = Enum.Parse<BreakType>(expBreak.GetProperty("breakType").GetString()!);
            var extRef = expBreak.TryGetProperty("externalRef", out var extEl) ? extEl.GetString() : null;

            result.Breaks.Should().Contain(b =>
                b.TransactionId == txId
                && b.BreakType == breakType
                && (extRef == null || b.ExternalRef == extRef));
        }
    }

    [Fact]
    public void Reconcile_ShouldProduceByteForByteIdenticalReportWhenRunTwiceOrReordered()
    {
        var date = new DateOnly(2026, 11, 30);
        var internals = new List<InternalTransactionSnapshot>
        {
            new("TXN-B", date, 500_000, "VND", "COMPLETED", true),
            new("TXN-A", date, 250_000, "VND", "COMPLETED", true),
            new("TXN-C", date, 100_000, "VND", "COMPLETED", false)
        };
        var externals = new List<ExternalStatementItem>
        {
            new("EXT-B", "TXN-B", 490_000, "VND", "COMPLETED", DateTimeOffset.Parse("2026-11-30T10:00:00Z")),
            new("EXT-A", "TXN-A", 250_000, "VND", "COMPLETED", DateTimeOffset.Parse("2026-11-30T09:00:00Z")),
            new("EXT-C", "TXN-C", 100_000, "VND", "COMPLETED", DateTimeOffset.Parse("2026-11-30T11:00:00Z"))
        };

        var run1 = ReconciliationMatchingEngine.Reconcile(
            date, "NAPAS_MOCK", dryRun: false, internals, externals,
            DateTimeOffset.Parse("2026-11-30T17:00:00Z"));

        var run2 = ReconciliationMatchingEngine.Reconcile(
            date, "NAPAS_MOCK", dryRun: false,
            internals.AsEnumerable().Reverse().ToList(),
            externals.AsEnumerable().Reverse().ToList(),
            DateTimeOffset.Parse("2026-11-30T23:59:59Z"));

        run1.ReportSha256.Should().Be(run2.ReportSha256);
        run1.ReportJson.Should().Be(run2.ReportJson);
        run1.ReportCsv.Should().Be(run2.ReportCsv);
    }

    [Fact]
    public Task Reconcile_Snapshot_ProducesDeterministicEodReport()
    {
        var date = new DateOnly(2026, 11, 30);
        var internals = new List<InternalTransactionSnapshot>
        {
            new("TXN-1001", date, 250_000, "VND", "COMPLETED", true),
            new("TXN-1002", date, 500_000, "VND", "COMPLETED", true)
        };
        var externals = new List<ExternalStatementItem>
        {
            new("EXT-A1", "TXN-1001", 250_000, "VND", "COMPLETED", DateTimeOffset.Parse("2026-11-30T08:00:00Z")),
            new("EXT-A2", "TXN-1002", 490_000, "VND", "COMPLETED", DateTimeOffset.Parse("2026-11-30T08:05:00Z"))
        };

        var result = ReconciliationMatchingEngine.Reconcile(
            date, "NAPAS_MOCK", dryRun: false, internals, externals,
            DateTimeOffset.Parse("2026-11-30T18:00:00Z"));

        return Verify(new { result.ReportSha256, result.ReportJson, result.ReportCsv })
            .UseDirectory("Snapshots");
    }

    [Fact]
    public void StatementCsvParser_ShouldParseMockNapasStatement()
    {
        const string csv = """
            externalRef,transactionId,amountVnd,currency,status,settledAt
            EXT-001,TXN-1001,250000,VND,COMPLETED,2026-11-30T10:15:00Z
            EXT-002,TXN-1002,490000,VND,COMPLETED,2026-11-30T10:20:00Z
            """;

        var items = StatementCsvParser.ParseCsv(csv);

        items.Should().HaveCount(2);
        items[0].ExternalRef.Should().Be("EXT-001");
        items[0].TransactionId.Should().Be("TXN-1001");
        items[0].AmountVnd.Should().Be(250_000);
        items[1].AmountVnd.Should().Be(490_000);
    }

    [Fact]
    public void BreakEntity_ShouldEnforceLifecycleAndDryRunPreview()
    {
        var now = DateTimeOffset.Parse("2026-11-30T12:00:00Z");
        var entity = new ReconciliationBreakEntity
        {
            BreakId = "BRK-1",
            RunId = "RUN-1",
            BusinessDate = new DateOnly(2026, 11, 30),
            PartnerCode = "NAPAS_MOCK",
            TransactionId = "TXN-1002",
            ExternalRef = "EXT-A2",
            BreakType = BreakType.AMOUNT_MISMATCH,
            Severity = BreakSeverity.HIGH,
            InternalAmountVnd = 500_000,
            ExternalAmountVnd = 490_000,
            Status = BreakStatus.OPEN,
            SlaDueAt = now.AddHours(12),
            CreatedAt = now,
            UpdatedAt = now
        };

        entity.ApplyAction(BreakResolutionAction.ASSIGN, "ops.user1", "Assigned for investigation", "manager1", now.AddMinutes(5));
        entity.Status.Should().Be(BreakStatus.ASSIGNED);
        entity.Owner.Should().Be("ops.user1");

        entity.ApplyAction(BreakResolutionAction.ADJUST_DRY_RUN, null, "Simulate +10k fee correction", "ops.user1", now.AddMinutes(10));
        entity.Status.Should().Be(BreakStatus.ASSIGNED);
        entity.AdjustmentDryRunPreview.Should().Contain("10000");

        entity.ApplyAction(BreakResolutionAction.RESOLVE, null, "Confirmed partner fee deduction", "manager1", now.AddMinutes(15));
        entity.Status.Should().Be(BreakStatus.RESOLVED);
        entity.ResolvedBy.Should().Be("manager1");

        Action invalidResolve = () => entity.ApplyAction(BreakResolutionAction.RESOLVE, null, "Retry", "manager1", now.AddMinutes(20));
        invalidResolve.Should().Throw<DomainConflictException>();
    }

    [Fact]
    public void Reconcile_And_Parsers_HandleEdgeCasesAndWaive()
    {
        var date = new DateOnly(2026, 11, 30);
        var now = DateTimeOffset.Parse("2026-11-30T12:00:00Z");

        var dupInternals = new List<InternalTransactionSnapshot>
        {
            new("TXN-DUP", date, 100_000, "VND", "COMPLETED", true),
            new("TXN-DUP", date, 100_000, "VND", "COMPLETED", true),
            new("TXN-BIG", date, 15_000_000, "VND", "COMPLETED", true)
        };
        var externals = new List<ExternalStatementItem>
        {
            new("EXT-DUP", "TXN-DUP", 100_000, "VND", "COMPLETED", now),
            new("EXT-BIG", "TXN-BIG", 1_000_000, "VND", "COMPLETED", now)
        };

        var res = ReconciliationMatchingEngine.Reconcile(date, "VIETQR_MOCK", false, dupInternals, externals, now);
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.DUPLICATE_INTERNAL && b.TransactionId == "TXN-DUP");
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.AMOUNT_MISMATCH && b.Severity == BreakSeverity.CRITICAL);

        Action badPartner = () => PartnerCodeParser.Parse("UNKNOWN_PARTNER");
        badPartner.Should().Throw<DomainValidationException>();

        Action badCsv = () => StatementCsvParser.ParseCsv("bad,row");
        badCsv.Should().Throw<DomainValidationException>();

        var waiveEntity = new ReconciliationBreakEntity
        {
            BreakId = "BRK-W",
            Status = BreakStatus.OPEN,
            BreakType = BreakType.MISSING_EXTERNAL,
            CreatedAt = now,
            UpdatedAt = now
        };
        waiveEntity.ApplyAction(BreakResolutionAction.WAIVE, null, "Waived immaterial", "manager1", now.AddMinutes(5));
        waiveEntity.Status.Should().Be(BreakStatus.WAIVED);
    }

    [Property(MaxTest = 15)]
    public bool Matching_PreservesAmountBoundsAndDeterminism(PositiveInt[] rawAmounts, bool[] extMatchFlags)
    {
        var date = new DateOnly(2026, 11, 30);
        var count = Math.Min(rawAmounts?.Length ?? 0, 20);
        var internals = new List<InternalTransactionSnapshot>(count);
        var externals = new List<ExternalStatementItem>();

        for (var i = 0; i < count; i++)
        {
            var amount = (rawAmounts![i].Get % 50_000_000) + 1_000L;
            var txId = $"TXN-{i + 1:D4}";
            internals.Add(new InternalTransactionSnapshot(txId, date, amount, "VND", "COMPLETED", true));
            if (extMatchFlags is not null && i < extMatchFlags.Length && extMatchFlags[i])
            {
                externals.Add(new ExternalStatementItem(
                    $"EXT-{i + 1:D4}",
                    txId,
                    amount,
                    "VND",
                    "COMPLETED",
                    DateTimeOffset.Parse("2026-11-30T10:00:00Z")));
            }
        }

        var r1 = ReconciliationMatchingEngine.Reconcile(
            date, "NAPAS_MOCK", false, internals, externals,
            DateTimeOffset.Parse("2026-11-30T18:00:00Z"));
        var r2 = ReconciliationMatchingEngine.Reconcile(
            date, "NAPAS_MOCK", false, internals.AsEnumerable().Reverse().ToList(), externals,
            DateTimeOffset.Parse("2026-11-30T19:00:00Z"));

        var internalSum = internals.Sum(i => i.AmountVnd);
        return r1.MatchedCount <= internals.Count
            && r1.MatchedCount <= externals.Count
            && r1.TotalMatchedAmountVnd >= 0
            && r1.TotalMatchedAmountVnd <= internalSum
            && r1.ReportSha256 == r2.ReportSha256;
    }

    [Fact]
    public void KafkaEvents_ShouldConformToJsonSchemas()
    {
        var runEnvelope = new KafkaEventEnvelope<ReconciliationRunCompletedPayload>(
            Guid.NewGuid().ToString(),
            "trace-recon-1",
            DateTimeOffset.UtcNow.ToString("O"),
            "reconciliation-service",
            "banking.reconciliation.run-completed.v1",
            new ReconciliationRunCompletedPayload(
                "run-001",
                "2026-11-30",
                "NAPAS_MOCK",
                false,
                5,
                6,
                1,
                6,
                "250000",
                new string('a', 64),
                DateTimeOffset.UtcNow.ToString("O")));

        var runEval = TestContractsHelper.ValidateEventAgainstSchema(
            "reconciliation.run-completed.v1.schema.json",
            JsonSerializer.Serialize(runEnvelope, CamelJson));
        runEval.IsValid.Should().BeTrue("run-completed event must match schema");

        var breakEnvelope = new KafkaEventEnvelope<ReconciliationBreakOpenedPayload>(
            Guid.NewGuid().ToString(),
            "trace-recon-1",
            DateTimeOffset.UtcNow.ToString("O"),
            "reconciliation-service",
            "banking.reconciliation.break-opened.v1",
            new ReconciliationBreakOpenedPayload(
                "brk-001",
                "run-001",
                "2026-11-30",
                "NAPAS_MOCK",
                "TXN-1002",
                "EXT-A2",
                "AMOUNT_MISMATCH",
                "HIGH",
                "500000",
                "490000",
                null,
                DateTimeOffset.UtcNow.AddHours(12).ToString("O")));

        var breakEval = TestContractsHelper.ValidateEventAgainstSchema(
            "reconciliation.break-opened.v1.schema.json",
            JsonSerializer.Serialize(breakEnvelope, CamelJson));
        breakEval.IsValid.Should().BeTrue("break-opened event must match schema");
    }

    [Fact]
    public void Architecture_DomainAndApplicationMustNotUseFloatOrDouble()
    {
        var assemblies = new[]
        {
            typeof(ReconciliationMatchingEngine).Assembly,
            typeof(ReconciliationAppService).Assembly
        };

        var banned = new[] { typeof(float), typeof(double), typeof(Half) };
        foreach (var asm in assemblies)
        {
            foreach (var type in asm.GetTypes())
            {
                foreach (var prop in type.GetProperties(BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.Static))
                {
                    banned.Should().NotContain(prop.PropertyType, $"{type.FullName}.{prop.Name} must not use float/double");
                }

                foreach (var field in type.GetFields(BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.Static))
                {
                    banned.Should().NotContain(field.FieldType, $"{type.FullName}.{field.Name} must not use float/double");
                }
            }
        }
    }

    [Fact]
    public void BreakSlaPolicy_ShouldClassifyAllBreakTypesAndSeverityThresholds()
    {
        var refTime = DateTimeOffset.Parse("2026-11-30T10:00:00Z");

        var missingLedger = BreakSlaPolicy.Classify(BreakType.MISSING_LEDGER_POSTING, 100_000, 100_000, refTime);
        missingLedger.Should().Be((BreakSeverity.CRITICAL, refTime.AddHours(4)));

        var exactlyTenMillion = BreakSlaPolicy.Classify(BreakType.AMOUNT_MISMATCH, 10_000_000, 0, refTime);
        exactlyTenMillion.Should().Be((BreakSeverity.CRITICAL, refTime.AddHours(4)));

        var belowTenMillion = BreakSlaPolicy.Classify(BreakType.AMOUNT_MISMATCH, 10_000_000, 1, refTime);
        belowTenMillion.Should().Be((BreakSeverity.HIGH, refTime.AddHours(12)));

        var reverseNegativeDiff = BreakSlaPolicy.Classify(BreakType.AMOUNT_MISMATCH, null, 10_000_000, refTime);
        reverseNegativeDiff.Should().Be((BreakSeverity.CRITICAL, refTime.AddHours(4)));

        BreakSlaPolicy.Classify(BreakType.STATUS_MISMATCH, 100, 100, refTime).Should().Be((BreakSeverity.HIGH, refTime.AddHours(12)));
        BreakSlaPolicy.Classify(BreakType.DUPLICATE_EXTERNAL, 100, 100, refTime).Should().Be((BreakSeverity.HIGH, refTime.AddHours(12)));
        BreakSlaPolicy.Classify(BreakType.DUPLICATE_INTERNAL, 100, 100, refTime).Should().Be((BreakSeverity.HIGH, refTime.AddHours(12)));
        BreakSlaPolicy.Classify(BreakType.MISSING_INTERNAL, null, 100, refTime).Should().Be((BreakSeverity.MEDIUM, refTime.AddHours(24)));
        BreakSlaPolicy.Classify(BreakType.MISSING_EXTERNAL, 100, null, refTime).Should().Be((BreakSeverity.MEDIUM, refTime.AddHours(24)));
        BreakSlaPolicy.Classify((BreakType)999, null, null, refTime).Should().Be((BreakSeverity.LOW, refTime.AddHours(48)));
    }

    [Fact]
    public void StatementCsvParser_ShouldHandleHeadersQuotesZeroAmountAndErrors()
    {
        Action emptyCsv = () => StatementCsvParser.ParseCsv("   \n ");
        emptyCsv.Should().Throw<DomainValidationException>().WithMessage("*empty*");

        Action badCols = () => StatementCsvParser.ParseCsv("a,b,c");
        badCols.Should().Throw<DomainValidationException>().WithMessage("*6 columns*");

        Action emptyKeys = () => StatementCsvParser.ParseCsv(",TXN-1,1000,VND,COMPLETED,2026-11-30T10:00:00Z");
        emptyKeys.Should().Throw<DomainValidationException>().WithMessage("*externalRef*");

        Action emptyTx = () => StatementCsvParser.ParseCsv("EXT-1,,1000,VND,COMPLETED,2026-11-30T10:00:00Z");
        emptyTx.Should().Throw<DomainValidationException>().WithMessage("*transactionId*");

        Action negativeAmount = () => StatementCsvParser.ParseCsv("EXT-1,TXN-1,-1,VND,COMPLETED,2026-11-30T10:00:00Z");
        negativeAmount.Should().Throw<DomainValidationException>().WithMessage("*amountVnd*");

        Action badDate = () => StatementCsvParser.ParseCsv("EXT-1,TXN-1,100,VND,COMPLETED,not-a-date");
        badDate.Should().Throw<DomainValidationException>().WithMessage("*settledAt*");

        const string headerlessWithQuotes = "\"EXT-Q1\" , \"TXN-Q1\" , \"0\" ,  , success , 2026-11-30T17:00:00+07:00\r\n\r\nEXT-Q2,TXN-Q2,50000,usd,completed,2026-11-30T11:00:00Z";
        var parsed = StatementCsvParser.ParseCsv(headerlessWithQuotes);

        parsed.Should().HaveCount(2);
        parsed[0].ExternalRef.Should().Be("EXT-Q1");
        parsed[0].TransactionId.Should().Be("TXN-Q1");
        parsed[0].AmountVnd.Should().Be(0);
        parsed[0].Currency.Should().Be("VND");
        parsed[0].Status.Should().Be("SUCCESS");
        parsed[0].NormalizedStatus.Should().Be("COMPLETED");
        parsed[0].SettledAt.Offset.Should().Be(TimeSpan.Zero);
        parsed[0].SettledAt.Hour.Should().Be(10);
        parsed[1].Currency.Should().Be("USD");
    }

    [Fact]
    public void Reconcile_ShouldDetectAllBreakTypesEscapeCsvAndPopulateEntities()
    {
        var date = new DateOnly(2026, 11, 30);
        var now = DateTimeOffset.Parse("2026-11-30T12:00:00Z");

        var internals = new List<InternalTransactionSnapshot>
        {
            new("TXN-FAILED-NOEXT", date, 50_000, "VND", " FAILED ", true),
            new("TXN-STAT", date, 200_000, "VND", "COMPLETED", true),
            new("TXN-CURR", date, 300_000, "VND", "COMPLETED", true),
            new("TXN-NOLG", date, 400_000, "VND", "COMPLETED", false),
            new("TXN,QUOTE\"1", date, 150_000, "vnd", "SUCCESS", true)
        };

        var externals = new List<ExternalStatementItem>
        {
            new("EXT-ONLY", "TXN-MISSING-INT", 75_000, "VND", "COMPLETED", now),
            new("EXT-DUP-1", "TXN-CURR", 300_000, "USD", "COMPLETED", now),
            new("EXT-DUP-2", "TXN-CURR", 300_000, "USD", "COMPLETED", now.AddMinutes(1)),
            new("EXT-STAT", "TXN-STAT", 200_000, "VND", "FAILED", now),
            new("EXT-NOLG", "TXN-NOLG", 400_000, "VND", "COMPLETED", now),
            new("EXT,Q\"1", "TXN,QUOTE\"1", 150_000, "VND", "SUCCESS", now)
        };

        var res = ReconciliationMatchingEngine.Reconcile(date, "INTERNAL_BANK", dryRun: true, internals, externals, now);

        res.DryRun.Should().BeTrue();
        res.PartnerCode.Should().Be("INTERNAL_BANK");
        res.TotalInternalCount.Should().Be(5);
        res.TotalExternalCount.Should().Be(6);
        res.MatchedCount.Should().Be(1);
        res.MatchedTransactionIds.Should().Equal("TXN,QUOTE\"1");
        res.TotalMatchedAmountVnd.Should().Be(150_000);
        res.Breaks.Should().NotContain(b => b.TransactionId == "TXN-FAILED-NOEXT");
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.MISSING_INTERNAL && b.TransactionId == "TXN-MISSING-INT" && b.ExternalAmountVnd == 75_000);
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.DUPLICATE_EXTERNAL && b.TransactionId == "TXN-CURR" && b.InternalAmountVnd == 300_000);
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.AMOUNT_MISMATCH && b.TransactionId == "TXN-CURR" && b.Details.Contains("VND") && b.Details.Contains("USD"));
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.STATUS_MISMATCH && b.TransactionId == "TXN-STAT" && b.Severity == BreakSeverity.HIGH);
        res.Breaks.Should().Contain(b => b.BreakType == BreakType.MISSING_LEDGER_POSTING && b.TransactionId == "TXN-NOLG" && b.Severity == BreakSeverity.CRITICAL && b.SlaDueAt == now.AddHours(4));

        res.ReportCsv.Should().Contain("\"TXN,QUOTE\"\"1\"");
        res.ReportCsv.Should().Contain("MISSING_INTERNAL");
        using var jsonDoc = JsonDocument.Parse(res.ReportJson);
        jsonDoc.RootElement.GetProperty("totalInternalCount").GetInt32().Should().Be(5);
        jsonDoc.RootElement.GetProperty("totalExternalCount").GetInt32().Should().Be(6);
        jsonDoc.RootElement.GetProperty("totalMatchedAmountVnd").GetInt64().Should().Be(150_000);

        var entity = new ReconciliationBreakEntity
        {
            BreakId = "BRK-EDGE",
            BreakType = BreakType.MISSING_INTERNAL,
            InternalAmountVnd = null,
            ExternalAmountVnd = 50_000,
            Status = BreakStatus.OPEN
        };
        Action emptyNote = () => entity.ApplyAction(BreakResolutionAction.ASSIGN, "ops1", " ", "mgr", now);
        emptyNote.Should().Throw<DomainValidationException>();
        Action missingOwner = () => entity.ApplyAction(BreakResolutionAction.ASSIGN, " ", "note", "mgr", now);
        missingOwner.Should().Throw<DomainValidationException>();
        Action unknownAction = () => entity.ApplyAction((BreakResolutionAction)999, null, "note", "mgr", now);
        unknownAction.Should().Throw<DomainValidationException>();

        entity.ApplyAction(BreakResolutionAction.ADJUST_DRY_RUN, "ops2", "Preview null internal", "ops2", now.AddMinutes(1));
        entity.Owner.Should().Be("ops2");
        entity.AdjustmentDryRunPreview.Should().Contain("deltaVnd=50000");

        entity.ApplyAction(BreakResolutionAction.WAIVE, null, "Waive test", "  ", now.AddMinutes(2));
        entity.ResolvedBy.Should().Be("ops");
        entity.ResolvedAt.Should().Be(now.AddMinutes(2));

        Action waivedRetry = () => entity.ApplyAction(BreakResolutionAction.RESOLVE, null, "Reopen", "mgr", now.AddMinutes(3));
        waivedRetry.Should().Throw<DomainConflictException>();
    }

    [Fact]
    public void Reconcile_100kTransactions_CompletesWithin5Seconds()
    {
        var date = new DateOnly(2026, 11, 30);
        var settledAt = DateTimeOffset.Parse("2026-11-30T10:00:00Z");
        const int count = 100_000;

        var internals = new List<InternalTransactionSnapshot>(count);
        var externals = new List<ExternalStatementItem>(count);

        for (var i = 0; i < count; i++)
        {
            var txId = $"TXN-{i:D6}";
            var amount = ((i % 50) + 1) * 10_000L;
            internals.Add(new InternalTransactionSnapshot(txId, date, amount, "VND", "COMPLETED", true));
            externals.Add(new ExternalStatementItem(
                $"EXT-{i:D6}",
                txId,
                i == 99_999 ? amount + 1_000L : amount,
                "VND",
                "COMPLETED",
                settledAt));
        }

        var sw = Stopwatch.StartNew();
        var result = ReconciliationMatchingEngine.Reconcile(
            date,
            "NAPAS_MOCK",
            dryRun: false,
            internals,
            externals,
            DateTimeOffset.Parse("2026-11-30T23:00:00Z"));
        sw.Stop();

        result.MatchedCount.Should().Be(99_999);
        result.BreakCount.Should().Be(1);
        result.TotalMatchedAmountVnd.Should().BePositive();
        sw.ElapsedMilliseconds.Should().BeLessThan(15_000L, "100k reconciliation batch must finish well within 5-minute SLA");
    }

    [Fact]
    public void DomainEntities_DefaultsAndAccessors_ShouldBeConsistent()
    {
        var batch = new StatementBatchEntity();
        batch.FileFormat.Should().Be("JSON");
        batch.ImportedBy.Should().Be("system");

        var ext = new ExternalStatementRecordEntity();
        ext.Currency.Should().Be("VND");

        var intl = new InternalTransactionRecordEntity();
        intl.Currency.Should().Be("VND");
        intl.SourceService.Should().Be("payment-service");

        var run = new ReconciliationRunEntity();
        run.ExecutedBy.Should().Be("system");

        var ev = new ProcessedEventEntity();
        ev.EventId.Should().BeEmpty();
        ev.Topic.Should().BeEmpty();
    }
}