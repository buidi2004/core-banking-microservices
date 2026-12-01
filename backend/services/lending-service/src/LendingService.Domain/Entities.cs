namespace LendingService.Domain;

public static class LoanAuthorizationPolicy
{
    public static void EnsureStaffCanDecide(string? staffRoles, string? staffUser, string applicantUserId)
    {
        EnsureStaffRole(staffRoles);
        if (!string.IsNullOrWhiteSpace(staffUser)
            && string.Equals(staffUser.Trim(), applicantUserId.Trim(), StringComparison.OrdinalIgnoreCase))
        {
            throw new MakerCheckerViolationException(
                "Vi phạm Maker-Checker: Người nộp hồ sơ vay không thể tự phê duyệt hoặc từ chối hồ sơ của chính mình.");
        }
    }

    public static void EnsureStaffRole(string? staffRoles)
    {
        if (string.IsNullOrWhiteSpace(staffRoles))
        {
            throw new LendingForbiddenException(
                "Chỉ cán bộ giao dịch viên (TELLER) hoặc kiểm soát viên (MANAGER) mới có quyền thực hiện thao tác này");
        }

        var upper = staffRoles.ToUpperInvariant();
        if (!upper.Contains("TELLER", StringComparison.Ordinal)
            && !upper.Contains("MANAGER", StringComparison.Ordinal)
            && !upper.Contains("ADMIN", StringComparison.Ordinal))
        {
            throw new LendingForbiddenException(
                "Chỉ cán bộ giao dịch viên (TELLER) hoặc kiểm soát viên (MANAGER) mới có quyền duyệt khoản vay");
        }
    }
}

public sealed class LoanContractEntity
{
    public Guid Id { get; set; }
    public string UserId { get; set; } = string.Empty;
    public string WalletId { get; set; } = string.Empty;
    public string ContractNumber { get; set; } = string.Empty;
    public string ProductType { get; set; } = string.Empty;
    public string ProductName { get; set; } = string.Empty;
    public decimal PrincipalAmount { get; set; }
    public decimal AnnualInterestRate { get; set; }
    public int TermMonths { get; set; }
    public decimal TotalInterest { get; set; }
    public decimal TotalRepayment { get; set; }
    public decimal RemainingPrincipal { get; set; }
    public decimal MonthlyPayment { get; set; }
    public string? Purpose { get; set; }
    public string Status { get; set; } = "PENDING_APPROVAL";
    public string? ApprovedBy { get; set; }
    public DateTimeOffset? ApprovedAt { get; set; }
    public string? RejectReason { get; set; }
    public DateTimeOffset? DisbursedAt { get; set; }
    public DateOnly? FirstDueDate { get; set; }
    public int CicGroup { get; set; } = 1;
    public string CicGroupName { get; set; } = "Nhóm 1 - Nợ đủ tiêu chuẩn";
    public int OverdueDays { get; set; }
    public decimal RiskProvisionAmount { get; set; }
    public decimal AccruedInterest { get; set; }
    public decimal LatePenaltyAmount { get; set; }
    public string? DisbursementTxId { get; set; }
    public string? PaymentConfirmationStatus { get; set; }
    public List<LoanScheduleItemEntity> ScheduleItems { get; set; } = [];
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
}

public sealed class LoanScheduleItemEntity
{
    public Guid Id { get; set; }
    public Guid LoanContractId { get; set; }
    public int TermNumber { get; set; }
    public DateOnly DueDate { get; set; }
    public decimal PrincipalAmount { get; set; }
    public decimal InterestAmount { get; set; }
    public decimal TotalAmount { get; set; }
    public decimal RemainingBalance { get; set; }
    public string Status { get; set; } = "UPCOMING";
    public DateOnly? PaidDate { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
}

public sealed class LoanIdempotencyRecordEntity
{
    public string IdempotencyKey { get; set; } = string.Empty;
    public string Operation { get; set; } = string.Empty;
    public string ResponseJson { get; set; } = string.Empty;
    public DateTimeOffset CreatedAt { get; set; }
}

public sealed class LoanAccrualLogEntity
{
    public Guid Id { get; set; }
    public Guid LoanContractId { get; set; }
    public DateOnly AccrualDate { get; set; }
    public decimal InterestAccruedVnd { get; set; }
    public decimal PenaltyAccruedVnd { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}

public sealed class ProcessedEventEntity
{
    public string EventId { get; set; } = string.Empty;
    public string Topic { get; set; } = string.Empty;
    public DateTimeOffset ProcessedAt { get; set; }
}