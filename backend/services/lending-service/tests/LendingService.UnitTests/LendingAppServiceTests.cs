using System.Net;
using System.Text;
using System.Text.Json;
using FluentAssertions;
using LendingService.Application;
using LendingService.Domain;
using LendingService.Infrastructure.Clients;
using Microsoft.Extensions.Logging;
using NSubstitute;

namespace LendingService.UnitTests;

public class LendingAppServiceTests
{
    private static (LendingAppService Service, ILoanRepository Repo, IPaymentInternalClient Payment, IRiskAssessmentClient Risk, ILoanEventPublisher Pub) CreateSut()
    {
        var repo = Substitute.For<ILoanRepository>();
        var payment = Substitute.For<IPaymentInternalClient>();
        var risk = Substitute.For<IRiskAssessmentClient>();
        var tokens = Substitute.For<IPinOtpTokenValidator>();
        var pub = Substitute.For<ILoanEventPublisher>();

        risk.AssessLoanApplicationAsync(Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<long>(), Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(new RiskAssessmentResult("APPROVE", 10, "v1", [], "dec-1", false, "OK"));
        payment.DisburseToWalletAsync(Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<long>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(new InternalPaymentResult(true, "tx-disb-1", "LN_DISB_1", "wallet-golden-1", 50_000_000, null, null));
        payment.CollectRepaymentAsync(Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<long>(), Arg.Any<long>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(new InternalPaymentResult(true, "tx-rep-1", "LN_RPAY_1", "wallet-golden-1", 10_000_000, null, null));

        var contracts = new Dictionary<Guid, LoanContractEntity>();
        var schedules = new Dictionary<Guid, List<LoanScheduleItemEntity>>();
        var idemRecords = new Dictionary<string, LoanIdempotencyRecordEntity>();

        repo.CreateContractAsync(Arg.Any<LoanContractEntity>(), Arg.Any<CancellationToken>())
            .Returns(ci =>
            {
                var c = ci.Arg<LoanContractEntity>();
                if (c.Id == Guid.Empty) c.Id = Guid.NewGuid();
                contracts[c.Id] = c;
                return c;
            });
        repo.FindContractAsync(Arg.Any<string>(), Arg.Any<string?>(), Arg.Any<CancellationToken>())
            .Returns(ci =>
            {
                var key = ci.ArgAt<string>(0);
                var uid = ci.ArgAt<string?>(1);
                var match = Guid.TryParse(key, out var g) && contracts.TryGetValue(g, out var byId)
                    ? byId
                    : contracts.Values.FirstOrDefault(x => x.ContractNumber == key);
                if (match is null) return null;
                return uid is null || match.UserId == uid ? match : null;
            });
        repo.UpdateContractAsync(Arg.Any<LoanContractEntity>(), Arg.Any<CancellationToken>())
            .Returns(ci =>
            {
                var c = ci.Arg<LoanContractEntity>();
                contracts[c.Id] = c;
                return Task.CompletedTask;
            });
        repo.SaveScheduleItemsAsync(Arg.Any<IReadOnlyList<LoanScheduleItemEntity>>(), Arg.Any<CancellationToken>())
            .Returns(ci =>
            {
                var items = ci.Arg<IReadOnlyList<LoanScheduleItemEntity>>();
                if (items.Count > 0)
                {
                    schedules[items[0].LoanContractId] = [.. items.OrderBy(x => x.TermNumber)];
                }

                return Task.CompletedTask;
            });
        repo.GetScheduleItemsAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>())
            .Returns(ci => schedules.GetValueOrDefault(ci.Arg<Guid>(), []));
        repo.GetScheduleItemAsync(Arg.Any<Guid>(), Arg.Any<int>(), Arg.Any<CancellationToken>())
            .Returns(ci => schedules.GetValueOrDefault(ci.Arg<Guid>(), []).FirstOrDefault(i => i.TermNumber == ci.Arg<int>()));
        repo.GetIdempotencyRecordAsync(Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(ci => idemRecords.GetValueOrDefault(ci.Arg<string>()));
        repo.SaveIdempotencyRecordAsync(Arg.Any<LoanIdempotencyRecordEntity>(), Arg.Any<CancellationToken>())
            .Returns(ci =>
            {
                var r = ci.Arg<LoanIdempotencyRecordEntity>();
                idemRecords[r.IdempotencyKey] = r;
                return Task.CompletedTask;
            });

        var svc = new LendingAppService(repo, payment, risk, tokens, pub);
        return (svc, repo, payment, risk, pub);
    }

    [Fact]
    public async Task GoldenContract_MatchesLoansApiGoldenFixtures()
    {
        using var golden = TestContractsHelper.ReadJson("golden/loans/loans_api_golden.v1.json");
        var endpoints = golden.RootElement.GetProperty("endpoints");
        var (svc, _, payment, _, pub) = CreateSut();

        // 1. GET /api/v1/loans/products
        var prodSpec = endpoints[0];
        var products = svc.GetProducts();
        var expProducts = prodSpec.GetProperty("expectedProducts");
        products.Should().HaveCount(expProducts.GetArrayLength());
        for (var i = 0; i < expProducts.GetArrayLength(); i++)
        {
            var exp = expProducts[i];
            products[i].ProductType.Should().Be(exp.GetProperty("productType").GetString());
            products[i].ProductName.Should().Be(exp.GetProperty("productName").GetString());
            products[i].MinAmount.Should().Be(exp.GetProperty("minAmount").GetDecimal());
            products[i].MaxAmount.Should().Be(exp.GetProperty("maxAmount").GetDecimal());
            products[i].AnnualRate.Should().Be(exp.GetProperty("annualRate").GetDecimal());
        }

        // 2. POST /api/v1/loans/apply
        var applySpec = endpoints[1];
        var reqBody = applySpec.GetProperty("requestBody");
        var userId = applySpec.GetProperty("headers").GetProperty("X-User-Id").GetString()!;
        var applied = await svc.ApplyLoanAsync(
            userId,
            new LoanApplicationRequest(
                reqBody.GetProperty("walletId").GetString(),
                reqBody.GetProperty("productType").GetString()!,
                reqBody.GetProperty("amount").GetDecimal(),
                reqBody.GetProperty("termMonths").GetInt32(),
                reqBody.GetProperty("purpose").GetString(),
                reqBody.GetProperty("pinToken").GetString()),
            "trace-golden");

        var expData = applySpec.GetProperty("expectedDataSubset");
        applied.UserId.Should().Be(expData.GetProperty("userId").GetString());
        applied.WalletId.Should().Be(expData.GetProperty("walletId").GetString());
        applied.ProductType.Should().Be(expData.GetProperty("productType").GetString());
        applied.PrincipalAmount.Should().Be(expData.GetProperty("principalAmount").GetDecimal());
        applied.Amount.Should().Be(expData.GetProperty("amount").GetDecimal());
        applied.AnnualInterestRate.Should().Be(expData.GetProperty("annualInterestRate").GetDecimal());
        applied.TermMonths.Should().Be(expData.GetProperty("termMonths").GetInt32());
        applied.TotalInterest.Should().Be(expData.GetProperty("totalInterest").GetDecimal());
        applied.TotalRepayment.Should().Be(expData.GetProperty("totalRepayment").GetDecimal());
        applied.MonthlyPayment.Should().Be(expData.GetProperty("monthlyPayment").GetDecimal());
        applied.Status.Should().Be(expData.GetProperty("status").GetString());
        applied.CicGroup.Should().Be(expData.GetProperty("cicGroup").GetInt32());
        applied.OverdueDays.Should().Be(expData.GetProperty("overdueDays").GetInt32());

        // 3. POST /api/v1/loans/{id}/approve with ROLE_USER -> Forbidden
        var unauthSpec = endpoints[2];
        var unauthUser = unauthSpec.GetProperty("headers").GetProperty("X-User-Id").GetString()!;
        var unauthRoles = unauthSpec.GetProperty("headers").GetProperty("X-User-Roles").GetString()!;
        Func<Task> unauthApprove = () => svc.ApproveLoanAsync(applied.Id!, unauthUser, unauthRoles, null, "trace-golden");
        await unauthApprove.Should().ThrowAsync<LendingForbiddenException>();

        // 4. Approve by TELLER -> calls payment-service internal disburse & publishes event
        var approved = await svc.ApproveLoanAsync(applied.Id!, "teller1", "ROLE_TELLER", "idem-app-1", "trace-golden");
        approved.Status.Should().Be("DISBURSED");
        await payment.Received(1).DisburseToWalletAsync(
            approved.ContractNumber,
            "golden-user-1",
            "wallet-golden-1",
            15_000_000L,
            Arg.Any<string>(),
            "trace-golden",
            Arg.Any<CancellationToken>());
        await pub.Received(1).PublishLoanEventAsync(
            "banking.loan.disbursed.v1",
            approved.ContractNumber,
            Arg.Is<KafkaEventEnvelope<LoanLifecycleEventPayload>>(e => e.Payload.EventType == "DISBURSED"),
            Arg.Any<CancellationToken>());

        // 5. Idempotency replay of repay with same X-Idempotency-Key -> only ONE payment call
        var r1 = await svc.RepayTermAsync(applied.Id!, "golden-user-1", new LoanRepaymentRequest(1, null, "pin-ok"), "idem-repay-t1", "trace-golden");
        var r2 = await svc.RepayTermAsync(applied.Id!, "golden-user-1", new LoanRepaymentRequest(1, null, "pin-ok"), "idem-repay-t1", "trace-golden");
        r1.PaidAmount.Should().Be(2_680_000m);
        r2.PaidAmount.Should().Be(2_680_000m);
        await payment.Received(1).CollectRepaymentAsync(
            approved.ContractNumber,
            "golden-user-1",
            "wallet-golden-1",
            2_680_000L,
            0L,
            "LOAN_REPAYMENT",
            Arg.Any<string>(),
            "trace-golden",
            Arg.Any<string>(),
            Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task ApplyLoan_ShouldBlockWhenRiskServiceReturnsBlock()
    {
        var (svc, repo, _, risk, _) = CreateSut();
        risk.AssessLoanApplicationAsync(Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<string>(), Arg.Any<long>(), Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(new RiskAssessmentResult("BLOCK", 950, "v1", ["KYC_TIER_1_EXCEEDED"], "dec-blk", false, "Blocked"));

        Func<Task> act = () => svc.ApplyLoanAsync(
            "u-1",
            new LoanApplicationRequest("w-1", "VAY_TIEU_DUNG_NHANH", 15_000_000m, 6, "Test", "pin-ok"),
            "trace-blk");

        await act.Should().ThrowAsync<LendingValidationException>().WithMessage("*Blocked*");
        await repo.DidNotReceive().CreateContractAsync(Arg.Any<LoanContractEntity>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task PaymentLifecycleEvent_IsIdempotent()
    {
        var (svc, repo, _, _, _) = CreateSut();
        repo.TryMarkEventProcessedAsync("evt-1", "banking.payment.transaction-lifecycle.v1", Arg.Any<DateTimeOffset>(), Arg.Any<CancellationToken>())
            .Returns(true, false);

        var first = await svc.HandlePaymentLifecycleEventAsync("evt-1", "tx-disb-1", "COMPLETED");
        var second = await svc.HandlePaymentLifecycleEventAsync("evt-1", "tx-disb-1", "COMPLETED");

        first.Should().BeTrue();
        second.Should().BeFalse();
        await repo.Received(1).MarkPaymentLifecycleConfirmedAsync("tx-disb-1", "COMPLETED", Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task EarlySettlement_And_DailyAccrualCic_ShouldWorkEndToEnd()
    {
        var (svc, repo, payment, _, pub) = CreateSut();
        var applied = await svc.ApplyLoanAsync(
            "u-settle",
            new LoanApplicationRequest("w-settle", "VAY_THAU_CHI", 10_000_000m, 3, "Overdraft", null, "otp-ok"),
            "trace-s");
        applied.AnnualInterestRate.Should().Be(13.5m);

        var approved = await svc.ApproveLoanAsync(applied.Id!, "teller1", "ROLE_TELLER", null, "trace-s");
        var schedule = await svc.GetLoanScheduleAsync(approved.Id!, "u-settle");
        schedule.Schedule.Should().HaveCount(3);

        var settled = await svc.SettleLoanEarlyAsync(approved.Id!, "u-settle", "pin-ok", "idem-settle-1", "trace-s");
        settled.Status.Should().Be("SETTLED");
        settled.IsFullyRepaid.Should().BeTrue();
        settled.PaidAmount.Should().Be(10_100_000m);

        await payment.Received(1).CollectRepaymentAsync(
            approved.ContractNumber,
            "u-settle",
            "w-settle",
            10_100_000L,
            100_000L,
            "LOAN_EARLY_SETTLEMENT",
            Arg.Any<string>(),
            "trace-s",
            Arg.Any<string>(),
            Arg.Any<CancellationToken>());
        await pub.Received(1).PublishLoanEventAsync(
            "banking.loan.repayment-received.v1",
            approved.ContractNumber,
            Arg.Is<KafkaEventEnvelope<LoanLifecycleEventPayload>>(e => e.Payload.EventType == "SETTLED"),
            Arg.Any<CancellationToken>());

        // Overdue contract triggers CIC Group 2 & delinquent event
        var overdueId = Guid.NewGuid();
        var overdueContract = new LoanContractEntity
        {
            Id = overdueId,
            ContractNumber = "LN-OD-1",
            UserId = "u-od",
            WalletId = "w-od",
            ProductType = "VAY_TIEU_DUNG_NHANH",
            ProductName = "Vay Tiêu Dùng Sen Hồng",
            PrincipalAmount = 10_000_000m,
            AnnualInterestRate = 14.4m,
            TermMonths = 6,
            RemainingPrincipal = 10_000_000m,
            Status = "DISBURSED",
            CicGroup = 1
        };
        repo.GetAllContractsAsync(Arg.Any<CancellationToken>()).Returns([overdueContract]);
        repo.GetScheduleItemsAsync(overdueId, Arg.Any<CancellationToken>()).Returns([
            new LoanScheduleItemEntity
            {
                Id = Guid.NewGuid(),
                LoanContractId = overdueId,
                TermNumber = 1,
                DueDate = new DateOnly(2026, 11, 10),
                PrincipalAmount = 2_500_000m,
                Status = "DUE"
            }
        ]);

        var cicReport = await svc.RunDailyAccrualAndCicAsync(new DateOnly(2026, 11, 30), "trace-cic");
        cicReport.TotalLoans.Should().Be(1);
        cicReport.Group2Count.Should().Be(1);
        cicReport.TotalRiskProvision.Should().Be(500_000.00m);
        await pub.Received(1).PublishLoanEventAsync(
            "banking.loan.delinquent.v1",
            "LN-OD-1",
            Arg.Is<KafkaEventEnvelope<LoanLifecycleEventPayload>>(e => e.Payload.EventType == "DELINQUENT"),
            Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task ApplyLoan_InvokesDualRunComparer_AndComparerLogsMatchDiffErrorSafely()
    {
        var (svc, repo, payment, risk, _) = CreateSut();
        var tokens = Substitute.For<IPinOtpTokenValidator>();
        var pub = Substitute.For<ILoanEventPublisher>();
        var comparer = Substitute.For<IDualRunScheduleComparer>();
        var sutWithDualRun = new LendingAppService(repo, payment, risk, tokens, pub, dualRunComparer: comparer);

        var applied = await sutWithDualRun.ApplyLoanAsync(
            "u-dual",
            new LoanApplicationRequest("w-dual", "VAY_TIEU_DUNG_NHANH", 15_000_000m, 6, "DualRun", PinToken: "pin-ok"),
            "trace-dual-1");

        await comparer.Received(1).CompareApplyScheduleAsync(
            applied.ContractNumber,
            "VAY_TIEU_DUNG_NHANH",
            15_000_000m,
            6,
            Arg.Is<AmortizationScheduleResult>(s => s.TotalInterest == 630_000m && s.Items.Count == 6),
            "trace-dual-1",
            Arg.Any<CancellationToken>());

        var schedule = LoanAmortizationCalculator.GenerateSchedule(15_000_000m, 14.4m, 6, new DateOnly(2026, 11, 30));
        var metrics = Substitute.For<IDualRunMetricsRecorder>();

        // 1. Exact Match
        var loggerMatch = new RecordingLogger<PaymentDualRunScheduleComparer>();
        var matchJson = JsonSerializer.Serialize(new
        {
            success = true,
            data = new
            {
                engine = "java-payment-service",
                totalInterestVnd = 630_000L,
                totalRepaymentVnd = 15_630_000L,
                firstMonthlyPaymentVnd = 2_680_000L,
                items = schedule.Items.Select(i => new
                {
                    termNumber = i.TermNumber,
                    principalVnd = (long)i.PrincipalAmount,
                    interestVnd = (long)i.InterestAmount,
                    totalVnd = (long)i.TotalAmount,
                    remainingBalanceVnd = (long)i.RemainingBalance
                })
            }
        });
        var matchHandler = new StubHttpMessageHandler(_ => new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent(matchJson, Encoding.UTF8, "application/json")
        });
        var matchClient = new HttpClient(matchHandler) { BaseAddress = new Uri("http://localhost:8083") };
        var sutMatch = new PaymentDualRunScheduleComparer(
            matchClient,
            new PaymentClientOptions { InternalApiKey = "k" },
            new DualRunOptions { Enabled = true, TimeoutMs = 500 },
            loggerMatch,
            metrics);

        await sutMatch.CompareApplyScheduleAsync("LN-M1", "VAY_TIEU_DUNG_NHANH", 15_000_000m, 6, schedule, "trace-m1");
        loggerMatch.Messages.Should().Contain(m => m.Contains("LENDING_DUAL_RUN_MATCH"));
        metrics.Received(1).RecordScheduleComparison("match", "VAY_TIEU_DUNG_NHANH");

        // 2. Diff (e.g. Overdraft 13.5% vs legacy 14.4%) -> logs warning without throwing
        var loggerDiff = new RecordingLogger<PaymentDualRunScheduleComparer>();
        var overdraftSchedule = LoanAmortizationCalculator.GenerateSchedule(10_000_000m, 13.5m, 3, new DateOnly(2026, 11, 30));
        var sutDiff = new PaymentDualRunScheduleComparer(
            matchClient,
            new PaymentClientOptions { InternalApiKey = "k" },
            new DualRunOptions { Enabled = true, TimeoutMs = 500 },
            loggerDiff,
            metrics);

        await sutDiff.CompareApplyScheduleAsync("LN-D1", "VAY_THAU_CHI", 10_000_000m, 3, overdraftSchedule, "trace-d1");
        loggerDiff.Messages.Should().Contain(m => m.Contains("LENDING_DUAL_RUN_DIFF"));
        metrics.Received(1).RecordScheduleComparison("mismatch", "VAY_THAU_CHI");

        // 3. HTTP error -> logs warning safely, never throws
        var loggerErr = new RecordingLogger<PaymentDualRunScheduleComparer>();
        var errClient = new HttpClient(new StubHttpMessageHandler(_ => new HttpResponseMessage(HttpStatusCode.InternalServerError)))
        {
            BaseAddress = new Uri("http://localhost:8083")
        };
        var sutErr = new PaymentDualRunScheduleComparer(
            errClient,
            new PaymentClientOptions { InternalApiKey = "k" },
            new DualRunOptions { Enabled = true, TimeoutMs = 500 },
            loggerErr,
            metrics);

        await sutErr.CompareApplyScheduleAsync("LN-E1", "VAY_TIEU_DUNG_NHANH", 15_000_000m, 6, schedule, "trace-e1");
        loggerErr.Messages.Should().Contain(m => m.Contains("LENDING_DUAL_RUN_ERROR"));
        metrics.Received(1).RecordScheduleComparison("error", "VAY_TIEU_DUNG_NHANH");
    }

    private sealed class StubHttpMessageHandler(Func<HttpRequestMessage, HttpResponseMessage> handler) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
            => Task.FromResult(handler(request));
    }

    private sealed class RecordingLogger<T> : ILogger<T>
    {
        public List<string> Messages { get; } = [];

        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;

        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter)
            => Messages.Add(formatter(state, exception));
    }
}