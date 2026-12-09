using System.Globalization;
using System.Text.Json;
using LendingService.Domain;

namespace LendingService.Application;

public sealed class LendingAppService(
    ILoanRepository repository,
    IPaymentInternalClient paymentClient,
    IRiskAssessmentClient riskClient,
    IPinOtpTokenValidator tokenValidator,
    ILoanEventPublisher eventPublisher,
    TimeProvider? timeProvider = null,
    IDualRunScheduleComparer? dualRunComparer = null)
{
    private static readonly JsonSerializerOptions CamelJson = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    private readonly TimeProvider _clock = timeProvider ?? TimeProvider.System;

    public IReadOnlyList<LoanProductDto> GetProducts()
        => LoanProductCatalog.GetAll()
            .Select(p => new LoanProductDto(
                p.ProductType,
                p.ProductName,
                p.Description,
                p.MinAmount,
                p.MaxAmount,
                p.AnnualRate,
                p.AvailableTerms))
            .ToList();

    public async Task<LoanApplicationResponse> ApplyLoanAsync(
        string userId,
        LoanApplicationRequest request,
        string traceId,
        CancellationToken ct = default)
    {
        var product = LoanProductCatalog.GetRequired(request.ProductType);
        if (request.Amount < product.MinAmount || request.Amount > product.MaxAmount)
        {
            throw new LendingValidationException(
                $"Hạn mức vay từ {product.MinAmount.ToString("0", CultureInfo.InvariantCulture)} đến {product.MaxAmount.ToString("0", CultureInfo.InvariantCulture)} VND");
        }

        if (!product.AvailableTerms.Contains(request.TermMonths))
        {
            throw new LendingValidationException(
                $"Kỳ hạn vay không hợp lệ cho gói {product.ProductType}. Hợp lệ: {string.Join(", ", product.AvailableTerms)} tháng");
        }

        var effectiveWalletId = request.WalletId?.Trim();
        if (string.IsNullOrWhiteSpace(effectiveWalletId))
        {
            var wallet = await paymentClient.GetWalletByUserIdAsync(userId, traceId, ct);
            if (!wallet.Found || string.IsNullOrWhiteSpace(wallet.WalletId))
            {
                throw new LendingValidationException($"Không tìm thấy ví cho người dùng {userId}");
            }

            effectiveWalletId = wallet.WalletId;
        }

        if (!string.IsNullOrWhiteSpace(request.OtpToken))
        {
            tokenValidator.ValidateOtp(request.OtpToken, "LOAN_APPLY");
        }
        else if (!string.IsNullOrWhiteSpace(request.PinToken))
        {
            tokenValidator.ValidatePin(userId, request.PinToken);
        }
        else
        {
            throw new LendingValidationException("Vui lòng nhập và xác thực mã OTP hoặc mã PIN trước khi nộp hồ sơ vay vốn");
        }

        var method = Enum.TryParse<RepaymentMethod>(request.RepaymentMethod?.Trim(), ignoreCase: true, out var parsedMethod)
            ? parsedMethod
            : RepaymentMethod.REDUCING_BALANCE;

        var now = _clock.GetUtcNow();
        var startDate = DateOnly.FromDateTime(now.UtcDateTime);
        var contractNumber = $"LN-{now.ToUnixTimeMilliseconds()}-{Random.Shared.Next(100, 999)}";

        var risk = await riskClient.AssessLoanApplicationAsync(
            contractNumber,
            traceId,
            userId,
            effectiveWalletId,
            (long)Math.Round(request.Amount, 0, MidpointRounding.AwayFromZero),
            product.ProductType,
            ct);

        if (string.Equals(risk.Decision, "BLOCK", StringComparison.OrdinalIgnoreCase))
        {
            throw new LendingValidationException($"Hồ sơ vay bị từ chối bởi kiểm soát rủi ro: {risk.Message}");
        }

        var schedule = LoanAmortizationCalculator.GenerateSchedule(
            request.Amount,
            product.AnnualRate,
            request.TermMonths,
            startDate,
            method);

        if (dualRunComparer is not null)
        {
            await dualRunComparer.CompareApplyScheduleAsync(
                contractNumber,
                product.ProductType,
                request.Amount,
                request.TermMonths,
                schedule,
                traceId,
                ct);
        }

        var contract = new LoanContractEntity
        {
            Id = Guid.NewGuid(),
            UserId = userId,
            WalletId = effectiveWalletId,
            ContractNumber = contractNumber,
            ProductType = product.ProductType,
            ProductName = product.ProductName,
            PrincipalAmount = request.Amount,
            AnnualInterestRate = product.AnnualRate,
            TermMonths = request.TermMonths,
            TotalInterest = schedule.TotalInterest,
            TotalRepayment = schedule.TotalRepayment,
            RemainingPrincipal = request.Amount,
            MonthlyPayment = schedule.FirstMonthlyPayment,
            Purpose = request.Purpose,
            Status = "PENDING_APPROVAL",
            CicGroup = 1,
            CicGroupName = "Nhóm 1 - Nợ đủ tiêu chuẩn",
            OverdueDays = 0,
            RiskProvisionAmount = 0m,
            CreatedAt = now,
            UpdatedAt = now
        };

        var saved = await repository.CreateContractAsync(contract, ct);
        return ToResponse(saved);
    }

    public async Task<IReadOnlyList<LoanApplicationResponse>> GetPendingLoansAsync(string? staffRoles, CancellationToken ct = default)
    {
        LoanAuthorizationPolicy.EnsureStaffRole(staffRoles);
        var list = await repository.GetPendingContractsAsync(ct);
        return list.Select(ToResponse).ToList();
    }

    public async Task<LoanApplicationResponse> ApproveLoanAsync(
        string loanId,
        string staffUsername,
        string? staffRoles,
        string? idempotencyKey,
        string traceId,
        CancellationToken ct = default)
    {
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            var cached = await repository.GetIdempotencyRecordAsync($"approve:{idempotencyKey}", ct);
            if (cached is not null)
            {
                return JsonSerializer.Deserialize<LoanApplicationResponse>(cached.ResponseJson, CamelJson)!;
            }
        }

        LoanAuthorizationPolicy.EnsureStaffRole(staffRoles);
        var contract = await FindContractRequiredAsync(loanId, null, ct);
        LoanAuthorizationPolicy.EnsureStaffCanDecide(staffRoles, staffUsername, contract.UserId);

        if (!string.Equals(contract.Status, "PENDING_APPROVAL", StringComparison.OrdinalIgnoreCase))
        {
            throw new LendingStateException($"Khoản vay không ở trạng thái chờ duyệt. Trạng thái hiện tại: {contract.Status}");
        }

        var amountVnd = (long)Math.Round(contract.PrincipalAmount, 0, MidpointRounding.AwayFromZero);
        var disbIdemKey = $"idem:loan:disb:{contract.ContractNumber}";
        var disbResult = await paymentClient.DisburseToWalletAsync(
            contract.ContractNumber,
            contract.UserId,
            contract.WalletId,
            amountVnd,
            disbIdemKey,
            traceId,
            ct);

        if (!disbResult.Success)
        {
            throw new LendingStateException($"Giải ngân vào ví thất bại: {disbResult.ErrorMessage}");
        }

        var now = _clock.GetUtcNow();
        var startDate = DateOnly.FromDateTime(now.UtcDateTime);
        var schedule = LoanAmortizationCalculator.GenerateSchedule(
            contract.PrincipalAmount,
            contract.AnnualInterestRate,
            contract.TermMonths,
            startDate);

        var scheduleEntities = schedule.Items.Select(item => new LoanScheduleItemEntity
        {
            Id = Guid.NewGuid(),
            LoanContractId = contract.Id,
            TermNumber = item.TermNumber,
            DueDate = item.DueDate,
            PrincipalAmount = item.PrincipalAmount,
            InterestAmount = item.InterestAmount,
            TotalAmount = item.TotalAmount,
            RemainingBalance = item.RemainingBalance,
            Status = item.TermNumber == 1 ? "DUE" : "UPCOMING",
            CreatedAt = now,
            UpdatedAt = now
        }).ToList();

        await repository.SaveScheduleItemsAsync(scheduleEntities, ct);

        contract.Status = "DISBURSED";
        contract.DisbursedAt = now;
        contract.FirstDueDate = startDate.AddMonths(1);
        contract.ApprovedBy = staffUsername;
        contract.ApprovedAt = now;
        contract.DisbursementTxId = disbResult.TransactionId;
        contract.PaymentConfirmationStatus = "INITIATED";
        contract.UpdatedAt = now;

        await repository.UpdateContractAsync(contract, ct);

        await PublishLoanEventAsync(
            "banking.loan.disbursed.v1",
            contract,
            "DISBURSED",
            null,
            amountVnd,
            amountVnd,
            0L,
            0L,
            traceId,
            now,
            ct);

        var response = ToResponse(contract);
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            await repository.SaveIdempotencyRecordAsync(new LoanIdempotencyRecordEntity
            {
                IdempotencyKey = $"approve:{idempotencyKey}",
                Operation = "APPROVE",
                ResponseJson = JsonSerializer.Serialize(response, CamelJson),
                CreatedAt = now
            }, ct);
        }

        return response;
    }

    public async Task<LoanApplicationResponse> RejectLoanAsync(
        string loanId,
        string staffUsername,
        string? staffRoles,
        string? reason,
        CancellationToken ct = default)
    {
        LoanAuthorizationPolicy.EnsureStaffRole(staffRoles);
        var contract = await FindContractRequiredAsync(loanId, null, ct);
        LoanAuthorizationPolicy.EnsureStaffCanDecide(staffRoles, staffUsername, contract.UserId);

        if (!string.Equals(contract.Status, "PENDING_APPROVAL", StringComparison.OrdinalIgnoreCase))
        {
            throw new LendingStateException($"Khoản vay không ở trạng thái chờ duyệt. Trạng thái hiện tại: {contract.Status}");
        }

        var now = _clock.GetUtcNow();
        contract.Status = "REJECTED";
        contract.ApprovedBy = staffUsername;
        contract.ApprovedAt = now;
        contract.RejectReason = string.IsNullOrWhiteSpace(reason) ? "Không đủ điều kiện cấp tín dụng" : reason.Trim();
        contract.UpdatedAt = now;

        await repository.UpdateContractAsync(contract, ct);
        return ToResponse(contract);
    }

    public async Task<IReadOnlyList<LoanApplicationResponse>> GetUserLoansAsync(string userId, CancellationToken ct = default)
    {
        var list = await repository.GetUserContractsAsync(userId, ct);
        return list.Select(ToResponse).ToList();
    }

    public async Task<LoanApplicationResponse> GetLoanDetailAsync(string loanId, string? userId, CancellationToken ct = default)
    {
        var contract = await FindContractRequiredAsync(loanId, userId, ct);
        return ToResponse(contract);
    }

    public async Task<LoanScheduleResponse> GetLoanScheduleAsync(string loanId, string? userId, CancellationToken ct = default)
    {
        var contract = await FindContractRequiredAsync(loanId, userId, ct);
        var items = await repository.GetScheduleItemsAsync(contract.Id, ct);
        var dtos = items.Select(item => new LoanScheduleItemDto(
            item.TermNumber,
            item.DueDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            item.PrincipalAmount,
            item.InterestAmount,
            item.TotalAmount,
            item.RemainingBalance,
            item.Status,
            item.PaidDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture))).ToList();

        return new LoanScheduleResponse(
            contract.ContractNumber,
            contract.PrincipalAmount,
            contract.TermMonths,
            dtos);
    }

    public async Task<LoanRepaymentResponse> RepayTermAsync(
        string loanId,
        string userId,
        LoanRepaymentRequest request,
        string? idempotencyKey,
        string traceId,
        CancellationToken ct = default)
    {
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            var cached = await repository.GetIdempotencyRecordAsync($"repay:{idempotencyKey}", ct);
            if (cached is not null)
            {
                return JsonSerializer.Deserialize<LoanRepaymentResponse>(cached.ResponseJson, CamelJson)!;
            }
        }

        if (!string.IsNullOrWhiteSpace(request.PinToken))
        {
            tokenValidator.ValidatePin(userId, request.PinToken);
        }

        var contract = await FindContractRequiredAsync(loanId, userId, ct);
        var item = await repository.GetScheduleItemAsync(contract.Id, request.TermNumber, ct)
            ?? throw new LendingValidationException($"Không tìm thấy kỳ hạn thanh toán {request.TermNumber}");

        if (string.Equals(item.Status, "PAID", StringComparison.OrdinalIgnoreCase))
        {
            throw new LendingStateException($"Kỳ hạn số {request.TermNumber} đã được thanh toán trước đó");
        }

        var payAmount = item.TotalAmount;
        if (request.Amount.HasValue && request.Amount.Value != payAmount)
        {
            throw new LendingValidationException(
                $"Số tiền thanh toán phải bằng số tiền của kỳ hạn: {payAmount:N2} VND");
        }

        var payAmountVnd = (long)Math.Round(payAmount, 0, MidpointRounding.AwayFromZero);
        var repayIdemKey = $"idem:loan:repay:{contract.ContractNumber}_T{request.TermNumber}";

        var debit = await paymentClient.CollectRepaymentAsync(
            contract.ContractNumber,
            userId,
            contract.WalletId,
            payAmountVnd,
            0L,
            "LOAN_REPAYMENT",
            repayIdemKey,
            traceId,
            $"Thanh toán kỳ nợ số {request.TermNumber} hợp đồng {contract.ContractNumber}",
            ct);

        if (!debit.Success)
        {
            throw new LendingStateException($"Trừ tiền ví trả nợ thất bại: {debit.ErrorMessage}");
        }

        var now = _clock.GetUtcNow();
        var today = DateOnly.FromDateTime(now.UtcDateTime);
        item.Status = "PAID";
        item.PaidDate = today;
        item.UpdatedAt = now;

        var newRemaining = Math.Max(0m, contract.RemainingPrincipal - item.PrincipalAmount);
        contract.RemainingPrincipal = newRemaining;

        var allTerms = await repository.GetScheduleItemsAsync(contract.Id, ct);
        var allPaid = allTerms.All(t => t.TermNumber == item.TermNumber || string.Equals(t.Status, "PAID", StringComparison.OrdinalIgnoreCase));
        if (allPaid)
        {
            contract.Status = "SETTLED";
        }

        contract.UpdatedAt = now;
        await repository.SaveScheduleItemsAsync([item], ct);
        await repository.UpdateContractAsync(contract, ct);

        await PublishLoanEventAsync(
            "banking.loan.repayment-received.v1",
            contract,
            allPaid ? "SETTLED" : "REPAYMENT_RECEIVED",
            request.TermNumber,
            payAmountVnd,
            (long)Math.Round(item.PrincipalAmount, 0, MidpointRounding.AwayFromZero),
            (long)Math.Round(item.InterestAmount, 0, MidpointRounding.AwayFromZero),
            0L,
            traceId,
            now,
            ct);

        var resp = new LoanRepaymentResponse(
            contract.ContractNumber,
            request.TermNumber,
            payAmount,
            newRemaining,
            "PAID",
            allPaid,
            $"Thanh toán kỳ hạn {request.TermNumber} thành công");

        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            await repository.SaveIdempotencyRecordAsync(new LoanIdempotencyRecordEntity
            {
                IdempotencyKey = $"repay:{idempotencyKey}",
                Operation = "REPAY",
                ResponseJson = JsonSerializer.Serialize(resp, CamelJson),
                CreatedAt = now
            }, ct);
        }

        return resp;
    }

    public async Task<LoanRepaymentResponse> SettleLoanEarlyAsync(
        string loanId,
        string userId,
        string? pinToken,
        string? idempotencyKey,
        string traceId,
        CancellationToken ct = default)
    {
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            var cached = await repository.GetIdempotencyRecordAsync($"settle:{idempotencyKey}", ct);
            if (cached is not null)
            {
                return JsonSerializer.Deserialize<LoanRepaymentResponse>(cached.ResponseJson, CamelJson)!;
            }
        }

        if (!string.IsNullOrWhiteSpace(pinToken))
        {
            tokenValidator.ValidatePin(userId, pinToken);
        }

        var contract = await FindContractRequiredAsync(loanId, userId, ct);
        if (!string.Equals(contract.Status, "DISBURSED", StringComparison.OrdinalIgnoreCase))
        {
            throw new LendingStateException($"Khoản vay không ở trạng thái đang giải ngân (DISBURSED). Trạng thái hiện tại: {contract.Status}");
        }

        var allTerms = await repository.GetScheduleItemsAsync(contract.Id, ct);
        var unpaidTerms = allTerms.Where(t => !string.Equals(t.Status, "PAID", StringComparison.OrdinalIgnoreCase)).ToList();
        if (unpaidTerms.Count == 0)
        {
            throw new LendingStateException("Khoản vay đã được thanh toán toàn bộ tất cả các kỳ");
        }

        var remainingPrincipal = unpaidTerms.Sum(t => t.PrincipalAmount);
        var settleCalc = LoanAmortizationCalculator.CalculateEarlySettlement(remainingPrincipal);
        var totalSettleVnd = (long)settleCalc.TotalSettleVnd;
        var penaltyFeeVnd = (long)settleCalc.PenaltyFeeVnd;
        var settleIdemKey = $"idem:loan:settle:{contract.ContractNumber}";

        var debit = await paymentClient.CollectRepaymentAsync(
            contract.ContractNumber,
            userId,
            contract.WalletId,
            totalSettleVnd,
            penaltyFeeVnd,
            "LOAN_EARLY_SETTLEMENT",
            settleIdemKey,
            traceId,
            $"Tất toán trước hạn hợp đồng vay {contract.ContractNumber} (Phí tất toán sớm 1%)",
            ct);

        if (!debit.Success)
        {
            throw new LendingStateException($"Trừ tiền ví để tất toán trước hạn thất bại: {debit.ErrorMessage}");
        }

        var now = _clock.GetUtcNow();
        var today = DateOnly.FromDateTime(now.UtcDateTime);
        foreach (var term in unpaidTerms)
        {
            term.Status = "PAID";
            term.PaidDate = today;
            term.RemainingBalance = 0m;
            term.UpdatedAt = now;
        }

        contract.Status = "SETTLED";
        contract.RemainingPrincipal = 0m;
        contract.UpdatedAt = now;

        await repository.SaveScheduleItemsAsync(unpaidTerms, ct);
        await repository.UpdateContractAsync(contract, ct);

        await PublishLoanEventAsync(
            "banking.loan.repayment-received.v1",
            contract,
            "SETTLED",
            0,
            totalSettleVnd,
            (long)settleCalc.RemainingPrincipalVnd,
            0L,
            penaltyFeeVnd,
            traceId,
            now,
            ct);

        var resp = new LoanRepaymentResponse(
            contract.ContractNumber,
            0,
            settleCalc.TotalSettleVnd,
            0m,
            "SETTLED",
            true,
            $"Tất toán trước hạn thành công hợp đồng vay {contract.ContractNumber}");

        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            await repository.SaveIdempotencyRecordAsync(new LoanIdempotencyRecordEntity
            {
                IdempotencyKey = $"settle:{idempotencyKey}",
                Operation = "SETTLE",
                ResponseJson = JsonSerializer.Serialize(resp, CamelJson),
                CreatedAt = now
            }, ct);
        }

        return resp;
    }

    public Task<CicDebtReportResponse> ClassifyCicDebtAsync(string? staffRoles, string traceId, CancellationToken ct = default)
    {
        LoanAuthorizationPolicy.EnsureStaffRole(staffRoles);
        var today = DateOnly.FromDateTime(_clock.GetUtcNow().UtcDateTime);
        return RunDailyAccrualAndCicAsync(today, traceId, ct);
    }

    public async Task<CicDebtReportResponse> RunDailyAccrualAndCicAsync(DateOnly asOfDate, string traceId, CancellationToken ct = default)
    {
        var contracts = await repository.GetAllContractsAsync(ct);
        var now = _clock.GetUtcNow();

        long g1Count = 0, g2Count = 0, g3Count = 0, g4Count = 0, g5Count = 0;
        decimal g1Amount = 0m, g2Amount = 0m, g3Amount = 0m, g4Amount = 0m, g5Amount = 0m;
        var totalPrincipal = 0m;
        var totalProvision = 0m;
        var responses = new List<LoanApplicationResponse>();

        foreach (var c in contracts)
        {
            if (string.Equals(c.Status, "SETTLED", StringComparison.OrdinalIgnoreCase)
                || string.Equals(c.Status, "REJECTED", StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            var remaining = c.RemainingPrincipal;
            totalPrincipal += remaining;

            var schedules = await repository.GetScheduleItemsAsync(c.Id, ct);
            var overdueDays = 0;
            var overduePrincipal = 0m;
            foreach (var item in schedules)
            {
                if (!string.Equals(item.Status, "PAID", StringComparison.OrdinalIgnoreCase) && item.DueDate < asOfDate)
                {
                    var days = asOfDate.DayNumber - item.DueDate.DayNumber;
                    if (days > overdueDays)
                    {
                        overdueDays = days;
                    }

                    overduePrincipal += item.PrincipalAmount;
                }
            }

            var prevGroup = c.CicGroup;
            var cic = CicDebtClassifier.Classify(overdueDays, remaining);
            totalProvision += cic.ProvisionAmount;

            switch (cic.Group)
            {
                case 1: g1Count++; g1Amount += remaining; break;
                case 2: g2Count++; g2Amount += remaining; break;
                case 3: g3Count++; g3Amount += remaining; break;
                case 4: g4Count++; g4Amount += remaining; break;
                default: g5Count++; g5Amount += remaining; break;
            }

            if (string.Equals(c.Status, "DISBURSED", StringComparison.OrdinalIgnoreCase)
                && !await repository.HasAccrualForDateAsync(c.Id, asOfDate, ct))
            {
                var dailyInterest = LoanAmortizationCalculator.CalculateDailyAccruedInterest(remaining, c.AnnualInterestRate, asOfDate);
                var dailyPenalty = overdueDays > 0
                    ? LoanAmortizationCalculator.CalculateLatePenalty(overduePrincipal, 1, c.AnnualInterestRate, asOfDate)
                    : 0m;

                c.AccruedInterest += dailyInterest;
                c.LatePenaltyAmount += dailyPenalty;
                await repository.SaveAccrualLogAsync(new LoanAccrualLogEntity
                {
                    Id = Guid.NewGuid(),
                    LoanContractId = c.Id,
                    AccrualDate = asOfDate,
                    InterestAccruedVnd = dailyInterest,
                    PenaltyAccruedVnd = dailyPenalty,
                    CreatedAt = now
                }, ct);
            }

            c.CicGroup = cic.Group;
            c.CicGroupName = cic.GroupName;
            c.OverdueDays = overdueDays;
            c.RiskProvisionAmount = cic.ProvisionAmount;
            c.UpdatedAt = now;
            await repository.UpdateContractAsync(c, ct);

            if (cic.Group >= 2 && prevGroup < cic.Group)
            {
                await PublishLoanEventAsync(
                    "banking.loan.delinquent.v1",
                    c,
                    "DELINQUENT",
                    null,
                    (long)Math.Round(overduePrincipal > 0m ? overduePrincipal : remaining, 0, MidpointRounding.AwayFromZero),
                    (long)Math.Round(overduePrincipal, 0, MidpointRounding.AwayFromZero),
                    (long)Math.Round(c.AccruedInterest, 0, MidpointRounding.AwayFromZero),
                    (long)Math.Round(c.LatePenaltyAmount, 0, MidpointRounding.AwayFromZero),
                    traceId,
                    now,
                    ct);
            }

            responses.Add(ToResponse(c));
        }

        return new CicDebtReportResponse(
            responses.Count,
            totalPrincipal,
            totalProvision,
            g1Count,
            g1Amount,
            g2Count,
            g2Amount,
            g3Count,
            g3Amount,
            g4Count,
            g4Amount,
            g5Count,
            g5Amount,
            responses);
    }

    public async Task<bool> HandlePaymentLifecycleEventAsync(
        string eventId,
        string transactionId,
        string status,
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

        await repository.MarkPaymentLifecycleConfirmedAsync(transactionId.Trim(), status.Trim().ToUpperInvariant(), ct);
        return true;
    }

    private async Task<LoanContractEntity> FindContractRequiredAsync(string loanIdOrContractNumber, string? userId, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(loanIdOrContractNumber))
        {
            throw new LendingValidationException("Mã hợp đồng vay không được để trống");
        }

        return await repository.FindContractAsync(loanIdOrContractNumber.Trim(), userId, ct)
            ?? throw new LendingValidationException($"Không tìm thấy hợp đồng vay: {loanIdOrContractNumber}");
    }

    private Task PublishLoanEventAsync(
        string topic,
        LoanContractEntity contract,
        string eventType,
        int? termNumber,
        long amountVnd,
        long? principalVnd,
        long? interestVnd,
        long? feeVnd,
        string traceId,
        DateTimeOffset now,
        CancellationToken ct)
    {
        var eventStatus = eventType == "DELINQUENT"
            ? "DELINQUENT"
            : contract.Status is "DISBURSED" or "SETTLED" ? contract.Status : "DISBURSED";
        var remStr = ((long)Math.Round(contract.RemainingPrincipal, 0, MidpointRounding.AwayFromZero)).ToString(CultureInfo.InvariantCulture);

        var envelope = new KafkaEventEnvelope<LoanLifecycleEventPayload>(
            Guid.NewGuid().ToString(),
            string.IsNullOrWhiteSpace(traceId) ? Guid.NewGuid().ToString() : traceId,
            now.ToString("O", CultureInfo.InvariantCulture),
            "lending-service",
            topic,
            new LoanLifecycleEventPayload(
                contract.Id.ToString(),
                contract.ContractNumber,
                contract.UserId,
                contract.WalletId,
                eventType,
                termNumber,
                amountVnd.ToString(CultureInfo.InvariantCulture),
                principalVnd?.ToString(CultureInfo.InvariantCulture),
                interestVnd?.ToString(CultureInfo.InvariantCulture),
                feeVnd?.ToString(CultureInfo.InvariantCulture),
                remStr,
                "VND",
                eventStatus,
                contract.CicGroup,
                contract.OverdueDays,
                now.ToString("O", CultureInfo.InvariantCulture)));

        return eventPublisher.PublishLoanEventAsync(topic, contract.ContractNumber, envelope, ct);
    }

    private static LoanApplicationResponse ToResponse(LoanContractEntity c)
        => new(
            c.Id.ToString(),
            c.ContractNumber,
            c.UserId,
            c.WalletId,
            c.ProductType,
            c.ProductName,
            c.PrincipalAmount,
            c.AnnualInterestRate,
            c.TermMonths,
            c.TotalInterest,
            c.TotalRepayment,
            c.MonthlyPayment,
            c.Status,
            c.DisbursedAt?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
            c.FirstDueDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            c.ApprovedBy,
            c.ApprovedAt?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
            c.RejectReason,
            c.CicGroup,
            c.CicGroupName,
            c.OverdueDays,
            c.RiskProvisionAmount);
}
