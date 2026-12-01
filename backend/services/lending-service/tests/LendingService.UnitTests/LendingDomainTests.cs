using System.Globalization;
using System.Reflection;
using System.Text.Json;
using FluentAssertions;
using FsCheck;
using FsCheck.Xunit;
using LendingService.Application;
using LendingService.Domain;

namespace LendingService.UnitTests;

public class LendingDomainTests
{
    private static readonly JsonSerializerOptions CamelJson = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    [Fact]
    public void Amortization_ShouldMatchAllSharedVectorsIncludingOverdraftRate()
    {
        using var doc = TestContractsHelper.ReadJson("testdata/lending/amortization_and_cic_vectors.v1.json");
        var cases = doc.RootElement.GetProperty("amortizationCases").EnumerateArray();
        var startDate = new DateOnly(2026, 11, 30);

        foreach (var c in cases)
        {
            var principal = c.GetProperty("principalVnd").GetDecimal();
            var rate = decimal.Parse(c.GetProperty("annualInterestRatePercent").GetString()!, CultureInfo.InvariantCulture);
            var termMonths = c.GetProperty("termMonths").GetInt32();

            var schedule = LoanAmortizationCalculator.GenerateSchedule(principal, rate, termMonths, startDate);

            schedule.TotalInterest.Should().Be(c.GetProperty("expectedTotalInterestVnd").GetDecimal(), c.GetProperty("id").GetString());
            schedule.TotalRepayment.Should().Be(c.GetProperty("expectedTotalRepaymentVnd").GetDecimal(), c.GetProperty("id").GetString());
            schedule.FirstMonthlyPayment.Should().Be(c.GetProperty("expectedFirstMonthlyPaymentVnd").GetDecimal(), c.GetProperty("id").GetString());

            var expTerms = c.GetProperty("schedule").EnumerateArray().ToList();
            schedule.Items.Should().HaveCount(expTerms.Count);
            for (var i = 0; i < expTerms.Count; i++)
            {
                var exp = expTerms[i];
                var act = schedule.Items[i];
                act.TermNumber.Should().Be(exp.GetProperty("termNumber").GetInt32());
                act.PrincipalAmount.Should().Be(exp.GetProperty("principalVnd").GetDecimal());
                act.InterestAmount.Should().Be(exp.GetProperty("interestVnd").GetDecimal());
                act.TotalAmount.Should().Be(exp.GetProperty("totalVnd").GetDecimal());
                act.RemainingBalance.Should().Be(exp.GetProperty("remainingBalanceVnd").GetDecimal());
            }
        }
    }

    [Fact]
    public void EarlySettlement_ShouldMatchAllSharedVectors()
    {
        using var doc = TestContractsHelper.ReadJson("testdata/lending/amortization_and_cic_vectors.v1.json");
        foreach (var c in doc.RootElement.GetProperty("earlySettlementCases").EnumerateArray())
        {
            var rem = c.GetProperty("remainingPrincipalVnd").GetDecimal();
            var rate = decimal.Parse(c.GetProperty("penaltyRate").GetString()!, CultureInfo.InvariantCulture);
            var calc = LoanAmortizationCalculator.CalculateEarlySettlement(rem, rate);

            calc.PenaltyFeeVnd.Should().Be(c.GetProperty("expectedPenaltyFeeVnd").GetDecimal(), c.GetProperty("id").GetString());
            calc.TotalSettleVnd.Should().Be(c.GetProperty("expectedTotalSettleVnd").GetDecimal(), c.GetProperty("id").GetString());
        }
    }

    [Fact]
    public void CicClassification_ShouldMatchAllBoundaryVectors()
    {
        using var doc = TestContractsHelper.ReadJson("testdata/lending/amortization_and_cic_vectors.v1.json");
        foreach (var c in doc.RootElement.GetProperty("cicClassificationCases").EnumerateArray())
        {
            var overdueDays = c.GetProperty("overdueDays").GetInt32();
            var remaining = c.GetProperty("remainingPrincipalVnd").GetDecimal();
            var res = CicDebtClassifier.Classify(overdueDays, remaining);

            res.Group.Should().Be(c.GetProperty("expectedGroup").GetInt32(), $"overdueDays={overdueDays}");
            res.ProvisionRate.Should().Be(decimal.Parse(c.GetProperty("expectedProvisionRate").GetString()!, CultureInfo.InvariantCulture));
            res.ProvisionAmount.Should().Be(decimal.Parse(c.GetProperty("expectedProvisionVnd").GetString()!, CultureInfo.InvariantCulture));
        }
    }

    [Fact]
    public void DailyAccrualAndLeapYear_ShouldComputeExactVndInterestAndLatePenalty()
    {
        var leapDayInterest = LoanAmortizationCalculator.CalculateDailyAccruedInterest(10_000_000m, 14.4m, new DateOnly(2024, 2, 29));
        var stdDayInterest = LoanAmortizationCalculator.CalculateDailyAccruedInterest(10_000_000m, 14.4m, new DateOnly(2026, 11, 30));

        leapDayInterest.Should().Be(Math.Round(10_000_000m * 0.144m / 366m, 0, MidpointRounding.AwayFromZero));
        stdDayInterest.Should().Be(Math.Round(10_000_000m * 0.144m / 365m, 0, MidpointRounding.AwayFromZero));
        leapDayInterest.Should().BeLessThanOrEqualTo(stdDayInterest);

        var penalty = LoanAmortizationCalculator.CalculateLatePenalty(2_500_000m, 15, 14.4m, new DateOnly(2026, 11, 30));
        penalty.Should().BePositive();
    }

    [Fact]
    public Task Schedule_Snapshot_MatchesApprovedAmortizationOutput()
    {
        var schedule = LoanAmortizationCalculator.GenerateSchedule(15_000_000m, 14.4m, 6, new DateOnly(2026, 11, 30));
        return Verify(schedule).UseDirectory("Snapshots");
    }

    [Property(MaxTest = 15)]
    public bool Amortization_ConservesPrincipalAndNonNegativeInterest(
        PositiveInt rawMillions,
        PositiveInt rawTermIdx,
        PositiveInt rawRateTenths,
        bool useAnnuity)
    {
        var principal = ((rawMillions.Get % 46) + 5) * 1_000_000m;
        var terms = new[] { 3, 6, 12, 24 }[rawTermIdx.Get % 4];
        var rate = ((rawRateTenths.Get % 161) + 80) / 10m;
        var method = useAnnuity ? RepaymentMethod.ANNUITY : RepaymentMethod.REDUCING_BALANCE;

        var res = LoanAmortizationCalculator.GenerateSchedule(
            principal, rate, terms, new DateOnly(2026, 11, 30), method);

        var sumPrincipal = res.Items.Sum(i => i.PrincipalAmount);
        var sumInterest = res.Items.Sum(i => i.InterestAmount);
        var allNonNegative = res.Items.All(i => i.PrincipalAmount > 0 && i.InterestAmount >= 0 && i.RemainingBalance >= 0);
        var endsAtZero = res.Items[^1].RemainingBalance == 0m;
        var totalConsistent = res.TotalInterest == sumInterest && res.TotalRepayment == principal + sumInterest;

        return sumPrincipal == principal && allNonNegative && endsAtZero && totalConsistent;
    }

    [Fact]
    public void AuthorizationPolicy_ShouldEnforceRoleAndMakerChecker()
    {
        Action cust = () => LoanAuthorizationPolicy.EnsureStaffCanDecide("ROLE_USER", "customer-1", "customer-2");
        cust.Should().Throw<LendingForbiddenException>();

        Action selfApprove = () => LoanAuthorizationPolicy.EnsureStaffCanDecide("ROLE_TELLER", "teller1", "teller1");
        selfApprove.Should().Throw<MakerCheckerViolationException>();

        Action valid = () => LoanAuthorizationPolicy.EnsureStaffCanDecide("ROLE_TELLER", "teller1", "user-123");
        valid.Should().NotThrow();
    }

    [Fact]
    public void LoanLifecycleEvents_ShouldConformToJsonSchema()
    {
        var topics = new[]
        {
            ("banking.loan.disbursed.v1", "DISBURSED", "DISBURSED"),
            ("banking.loan.repayment-received.v1", "REPAYMENT_RECEIVED", "DISBURSED"),
            ("banking.loan.repayment-received.v1", "SETTLED", "SETTLED"),
            ("banking.loan.delinquent.v1", "DELINQUENT", "DELINQUENT")
        };

        foreach (var (topic, eventType, status) in topics)
        {
            var envelope = new KafkaEventEnvelope<LoanLifecycleEventPayload>(
                Guid.NewGuid().ToString(),
                "trace-loan-1",
                DateTimeOffset.UtcNow.ToString("O"),
                "lending-service",
                topic,
                new LoanLifecycleEventPayload(
                    Guid.NewGuid().ToString(),
                    "LN-1001",
                    "user-1",
                    "wallet-1",
                    eventType,
                    1,
                    "2680000",
                    "2500000",
                    "180000",
                    "0",
                    "12500000",
                    "VND",
                    status,
                    1,
                    0,
                    DateTimeOffset.UtcNow.ToString("O")));

            var eval = TestContractsHelper.ValidateLoanLifecycleEvent(JsonSerializer.Serialize(envelope, CamelJson));
            eval.IsValid.Should().BeTrue($"{topic}/{eventType} must validate against loan.lifecycle.v1.schema.json");
        }
    }

    [Fact]
    public void RiskProto_LocalCopyMustMatchContractsSourceOfTruth()
    {
        var contractsProto = File.ReadAllText(Path.Combine(TestContractsHelper.FindContractsDir(), "proto", "risk", "v1", "risk.proto"));
        var localProtoPath = Path.GetFullPath(Path.Combine(
            TestContractsHelper.FindContractsDir(),
            "..", "backend", "services", "lending-service", "src", "LendingService.Infrastructure", "Protos", "risk", "v1", "risk.proto"));

        File.ReadAllText(localProtoPath).Should().Be(contractsProto);
    }

    [Fact]
    public void Architecture_DomainAndApplicationMustNotUseFloatOrDouble()
    {
        var assemblies = new[]
        {
            typeof(LoanAmortizationCalculator).Assembly,
            typeof(LendingAppService).Assembly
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
    public void DomainGuardsAndAnnuityExactMath_ShouldBeEnforced()
    {
        var date = new DateOnly(2026, 11, 30);

        Action zeroPrincipal = () => LoanAmortizationCalculator.GenerateSchedule(0m, 14.4m, 6, date);
        zeroPrincipal.Should().Throw<LendingValidationException>();

        Action zeroTerm = () => LoanAmortizationCalculator.GenerateSchedule(5_000_000m, 14.4m, 0, date);
        zeroTerm.Should().Throw<LendingValidationException>();

        var zeroRateAnnuity = LoanAmortizationCalculator.GenerateSchedule(6_000_000m, 0m, 6, date, RepaymentMethod.ANNUITY);
        zeroRateAnnuity.TotalInterest.Should().Be(0m);
        zeroRateAnnuity.TotalRepayment.Should().Be(6_000_000m);
        zeroRateAnnuity.FirstMonthlyPayment.Should().Be(1_000_000m);
        zeroRateAnnuity.Items[0].DueDate.Should().Be(new DateOnly(2026, 12, 30));
        zeroRateAnnuity.Items[^1].RemainingBalance.Should().Be(0m);

        var annuity144 = LoanAmortizationCalculator.GenerateSchedule(10_000_000m, 14.4m, 6, date, RepaymentMethod.ANNUITY);
        annuity144.Items.Sum(i => i.PrincipalAmount).Should().Be(10_000_000m);
        annuity144.TotalInterest.Should().Be(424_174m);
        annuity144.TotalRepayment.Should().Be(10_424_174m);
        annuity144.FirstMonthlyPayment.Should().Be(1_737_362m);
        annuity144.Items[^1].RemainingBalance.Should().Be(0m);

        var entity = new LoanContractEntity();
        entity.Status.Should().Be("PENDING_APPROVAL");
        entity.CicGroup.Should().Be(1);
        entity.CicGroupName.Should().Contain("Nhóm 1");
        new LoanScheduleItemEntity().Status.Should().Be("UPCOMING");
        new LoanAccrualLogEntity().LoanContractId.Should().Be(Guid.Empty);
        new LoanIdempotencyRecordEntity().IdempotencyKey.Should().BeEmpty();

        Action negEarly = () => LoanAmortizationCalculator.CalculateEarlySettlement(-1m);
        negEarly.Should().Throw<LendingValidationException>();
        var zeroEarly = LoanAmortizationCalculator.CalculateEarlySettlement(0m);
        zeroEarly.Should().Be(new EarlySettlementCalculation(0m, 0m, 0m));

        LoanAmortizationCalculator.CalculateDailyAccruedInterest(0m, 14.4m, date).Should().Be(0m);
        LoanAmortizationCalculator.CalculateDailyAccruedInterest(10_000_000m, 0m, date).Should().Be(0m);

        LoanAmortizationCalculator.CalculateLatePenalty(0m, 10, 14.4m, date).Should().Be(0m);
        LoanAmortizationCalculator.CalculateLatePenalty(2_500_000m, 0, 14.4m, date).Should().Be(0m);
        LoanAmortizationCalculator.CalculateLatePenalty(2_500_000m, 10, 0m, date).Should().Be(0m);

        var expectedStdPenalty = Math.Round(2_500_000m * 0.144m * 1.5m * 15m / 365m, 0, MidpointRounding.AwayFromZero);
        LoanAmortizationCalculator.CalculateLatePenalty(2_500_000m, 15, 14.4m, date).Should().Be(expectedStdPenalty);

        var expectedLeapPenalty = Math.Round(2_500_000m * 0.144m * 1.5m * 15m / 366m, 0, MidpointRounding.AwayFromZero);
        LoanAmortizationCalculator.CalculateLatePenalty(2_500_000m, 15, 14.4m, new DateOnly(2024, 2, 29)).Should().Be(expectedLeapPenalty);

        LoanProductCatalog.GetRequired(" vay_thau_chi ").AnnualRate.Should().Be(13.5m);
        Action badProduct = () => LoanProductCatalog.GetRequired("INVALID_PACK");
        badProduct.Should().Throw<LendingValidationException>();

        Action noRole = () => LoanAuthorizationPolicy.EnsureStaffCanDecide(null, "staff", "user");
        noRole.Should().Throw<LendingForbiddenException>();
        Action adminAllowed = () => LoanAuthorizationPolicy.EnsureStaffCanDecide("role_admin", " Admin ", "user-1");
        adminAllowed.Should().NotThrow();
        Action selfCase = () => LoanAuthorizationPolicy.EnsureStaffCanDecide("MANAGER", " Teller1 ", "teller1");
        selfCase.Should().Throw<MakerCheckerViolationException>();

        var negCic = CicDebtClassifier.Classify(5, -500_000m);
        negCic.Group.Should().Be(1);
        negCic.ProvisionAmount.Should().Be(0m);
        negCic.GroupName.Should().Contain("Nhóm 1");
    }
}