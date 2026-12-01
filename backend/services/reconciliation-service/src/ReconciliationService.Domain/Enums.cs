namespace ReconciliationService.Domain;

public enum PartnerCode
{
    NAPAS_MOCK,
    VIETQR_MOCK,
    INTERNAL_BANK
}

public static class PartnerCodeParser
{
    public static PartnerCode Parse(string value)
    {
        if (!Enum.TryParse<PartnerCode>(value?.Trim(), ignoreCase: false, out var parsed)
            || !Enum.IsDefined(parsed))
        {
            throw new DomainValidationException($"Unsupported partnerCode '{value}'. Allowed: NAPAS_MOCK, VIETQR_MOCK, INTERNAL_BANK.");
        }

        return parsed;
    }
}

public enum BreakType
{
    MISSING_INTERNAL,
    MISSING_EXTERNAL,
    AMOUNT_MISMATCH,
    STATUS_MISMATCH,
    DUPLICATE_EXTERNAL,
    DUPLICATE_INTERNAL,
    MISSING_LEDGER_POSTING
}

public enum BreakSeverity
{
    LOW,
    MEDIUM,
    HIGH,
    CRITICAL
}

public enum BreakStatus
{
    OPEN,
    ASSIGNED,
    RESOLVED,
    WAIVED
}

public enum BreakResolutionAction
{
    ASSIGN,
    ADJUST_DRY_RUN,
    RESOLVE,
    WAIVE
}

public class DomainValidationException(string message) : Exception(message);

public class DomainConflictException(string message) : Exception(message);