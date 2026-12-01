using System.Text.Json.Serialization;

namespace LendingService.Application;

public sealed record LoanProductDto(
    string ProductType,
    string ProductName,
    string Description,
    decimal MinAmount,
    decimal MaxAmount,
    decimal AnnualRate,
    IReadOnlyList<int> AvailableTerms);

public sealed record LoanApplicationRequest(
    string? WalletId,
    string ProductType,
    decimal Amount,
    int TermMonths,
    string? Purpose = null,
    string? PinToken = null,
    string? OtpToken = null,
    string? Otp = null,
    string? RepaymentMethod = null);

public sealed record LoanApplicationResponse(
    string? Id,
    string ContractNumber,
    string UserId,
    string WalletId,
    string ProductType,
    string ProductName,
    decimal PrincipalAmount,
    decimal AnnualInterestRate,
    int TermMonths,
    decimal TotalInterest,
    decimal TotalRepayment,
    decimal MonthlyPayment,
    string Status,
    string? DisbursedAt,
    string? FirstDueDate,
    string? ApprovedBy,
    string? ApprovedAt,
    string? RejectReason,
    int CicGroup,
    string CicGroupName,
    int OverdueDays,
    decimal RiskProvisionAmount)
{
    public decimal Amount => PrincipalAmount;
}

public sealed record LoanScheduleItemDto(
    int TermNumber,
    string DueDate,
    decimal PrincipalAmount,
    decimal InterestAmount,
    decimal TotalAmount,
    decimal RemainingBalance,
    string Status,
    string? PaidDate);

public sealed record LoanScheduleResponse(
    string ContractNumber,
    decimal PrincipalAmount,
    int TermMonths,
    IReadOnlyList<LoanScheduleItemDto> Schedule);

public sealed record LoanRepaymentRequest(
    int TermNumber,
    decimal? Amount = null,
    string? PinToken = null);

public sealed record LoanRepaymentResponse(
    string ContractNumber,
    int TermNumber,
    decimal PaidAmount,
    decimal RemainingPrincipal,
    string Status,
    [property: JsonPropertyName("isFullyRepaid")] bool IsFullyRepaid,
    string Message);

public sealed record CicDebtReportResponse(
    long TotalLoans,
    decimal TotalPrincipalOutstanding,
    decimal TotalRiskProvision,
    long Group1Count,
    decimal Group1Amount,
    long Group2Count,
    decimal Group2Amount,
    long Group3Count,
    decimal Group3Amount,
    long Group4Count,
    decimal Group4Amount,
    long Group5Count,
    decimal Group5Amount,
    IReadOnlyList<LoanApplicationResponse> Contracts);