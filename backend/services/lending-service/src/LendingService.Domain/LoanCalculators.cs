namespace LendingService.Domain;

public sealed record AmortizationTermItem(
    int TermNumber,
    DateOnly DueDate,
    decimal PrincipalAmount,
    decimal InterestAmount,
    decimal TotalAmount,
    decimal RemainingBalance);

public sealed record AmortizationScheduleResult(
    decimal TotalInterest,
    decimal TotalRepayment,
    decimal FirstMonthlyPayment,
    IReadOnlyList<AmortizationTermItem> Items);

public sealed record EarlySettlementCalculation(
    decimal RemainingPrincipalVnd,
    decimal PenaltyFeeVnd,
    decimal TotalSettleVnd);

public sealed record CicClassificationResult(
    int Group,
    string GroupName,
    decimal ProvisionRate,
    decimal ProvisionAmount);

public static class LoanAmortizationCalculator
{
    public static AmortizationScheduleResult GenerateSchedule(
        decimal principalVnd,
        decimal annualRatePercent,
        int termMonths,
        DateOnly startDate,
        RepaymentMethod method = RepaymentMethod.REDUCING_BALANCE)
    {
        if (principalVnd <= 0m)
        {
            throw new LendingValidationException("Số tiền vay phải lớn hơn 0.");
        }

        if (termMonths <= 0)
        {
            throw new LendingValidationException("Kỳ hạn vay phải lớn hơn 0.");
        }

        var annualFraction = Math.Round(annualRatePercent / 100m, 6, MidpointRounding.AwayFromZero);
        var monthlyRate = Math.Round(annualFraction / 12m, 6, MidpointRounding.AwayFromZero);

        return method == RepaymentMethod.ANNUITY
            ? GenerateAnnuity(principalVnd, monthlyRate, termMonths, startDate)
            : GenerateReducingBalance(principalVnd, monthlyRate, termMonths, startDate);
    }

    private static AmortizationScheduleResult GenerateReducingBalance(
        decimal principalVnd,
        decimal monthlyRate,
        int termMonths,
        DateOnly startDate)
    {
        var monthlyPrincipal = Math.Round(principalVnd / termMonths, 0, MidpointRounding.AwayFromZero);
        var currentRemaining = principalVnd;
        var totalInterest = 0m;
        var firstMonthlyPayment = 0m;
        var items = new List<AmortizationTermItem>(termMonths);

        for (var i = 1; i <= termMonths; i++)
        {
            var termPrincipal = i == termMonths ? currentRemaining : monthlyPrincipal;
            var termInterest = Math.Round(currentRemaining * monthlyRate, 0, MidpointRounding.AwayFromZero);
            var termTotal = termPrincipal + termInterest;
            var balanceAfter = currentRemaining - termPrincipal;

            totalInterest += termInterest;
            if (i == 1)
            {
                firstMonthlyPayment = termTotal;
            }

            items.Add(new AmortizationTermItem(
                i,
                startDate.AddMonths(i),
                termPrincipal,
                termInterest,
                termTotal,
                balanceAfter));

            currentRemaining = balanceAfter;
        }

        return new AmortizationScheduleResult(
            totalInterest,
            principalVnd + totalInterest,
            firstMonthlyPayment,
            items);
    }

    private static AmortizationScheduleResult GenerateAnnuity(
        decimal principalVnd,
        decimal monthlyRate,
        int termMonths,
        DateOnly startDate)
    {
        decimal fixedPayment;
        if (monthlyRate == 0m)
        {
            fixedPayment = Math.Round(principalVnd / termMonths, 0, MidpointRounding.AwayFromZero);
        }
        else
        {
            var factor = 1m;
            var step = 1m + monthlyRate;
            for (var k = 0; k < termMonths; k++)
            {
                factor *= step;
            }

            fixedPayment = Math.Round(principalVnd * monthlyRate * factor / (factor - 1m), 0, MidpointRounding.AwayFromZero);
        }

        var currentRemaining = principalVnd;
        var totalInterest = 0m;
        var firstMonthlyPayment = 0m;
        var items = new List<AmortizationTermItem>(termMonths);

        for (var i = 1; i <= termMonths; i++)
        {
            var termInterest = Math.Round(currentRemaining * monthlyRate, 0, MidpointRounding.AwayFromZero);
            var termPrincipal = i == termMonths
                ? currentRemaining
                : Math.Max(1m, Math.Min(currentRemaining, fixedPayment - termInterest));
            var termTotal = termPrincipal + termInterest;
            var balanceAfter = currentRemaining - termPrincipal;

            totalInterest += termInterest;
            if (i == 1)
            {
                firstMonthlyPayment = termTotal;
            }

            items.Add(new AmortizationTermItem(
                i,
                startDate.AddMonths(i),
                termPrincipal,
                termInterest,
                termTotal,
                balanceAfter));

            currentRemaining = balanceAfter;
        }

        return new AmortizationScheduleResult(
            totalInterest,
            principalVnd + totalInterest,
            firstMonthlyPayment,
            items);
    }

    public static EarlySettlementCalculation CalculateEarlySettlement(
        decimal remainingPrincipalVnd,
        decimal penaltyRate = 0.01m)
    {
        if (remainingPrincipalVnd < 0m)
        {
            throw new LendingValidationException("Dư nợ gốc còn lại không hợp lệ.");
        }

        var penaltyFee = Math.Round(remainingPrincipalVnd * penaltyRate, 0, MidpointRounding.AwayFromZero);
        return new EarlySettlementCalculation(remainingPrincipalVnd, penaltyFee, remainingPrincipalVnd + penaltyFee);
    }

    public static decimal CalculateDailyAccruedInterest(
        decimal remainingPrincipalVnd,
        decimal annualRatePercent,
        DateOnly accrualDate)
    {
        if (remainingPrincipalVnd <= 0m || annualRatePercent <= 0m)
        {
            return 0m;
        }

        var daysInYear = DateTime.IsLeapYear(accrualDate.Year) ? 366m : 365m;
        return Math.Round(remainingPrincipalVnd * (annualRatePercent / 100m) / daysInYear, 0, MidpointRounding.AwayFromZero);
    }

    public static decimal CalculateLatePenalty(
        decimal overduePrincipalVnd,
        int overdueDays,
        decimal annualRatePercent,
        DateOnly asOfDate)
    {
        if (overduePrincipalVnd <= 0m || overdueDays <= 0 || annualRatePercent <= 0m)
        {
            return 0m;
        }

        var daysInYear = DateTime.IsLeapYear(asOfDate.Year) ? 366m : 365m;
        return Math.Round(
            overduePrincipalVnd * (annualRatePercent / 100m) * 1.5m * overdueDays / daysInYear,
            0,
            MidpointRounding.AwayFromZero);
    }
}

public static class CicDebtClassifier
{
    public static CicClassificationResult Classify(int overdueDays, decimal remainingPrincipalVnd)
    {
        var safeRemaining = remainingPrincipalVnd < 0m ? 0m : remainingPrincipalVnd;
        int group;
        string groupName;
        decimal rate;

        if (overdueDays <= 10)
        {
            group = 1;
            groupName = "Nhóm 1 - Nợ đủ tiêu chuẩn";
            rate = 0.00m;
        }
        else if (overdueDays <= 90)
        {
            group = 2;
            groupName = "Nhóm 2 - Nợ cần chú ý";
            rate = 0.05m;
        }
        else if (overdueDays <= 180)
        {
            group = 3;
            groupName = "Nhóm 3 - Nợ dưới tiêu chuẩn";
            rate = 0.20m;
        }
        else if (overdueDays <= 360)
        {
            group = 4;
            groupName = "Nhóm 4 - Nợ nghi ngờ";
            rate = 0.50m;
        }
        else
        {
            group = 5;
            groupName = "Nhóm 5 - Nợ có khả năng mất vốn";
            rate = 1.00m;
        }

        var provision = Math.Round(safeRemaining * rate, 2, MidpointRounding.AwayFromZero);
        return new CicClassificationResult(group, groupName, rate, provision);
    }
}