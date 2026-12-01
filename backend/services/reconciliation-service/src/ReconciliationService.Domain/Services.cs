using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace ReconciliationService.Domain;

public static class BreakSlaPolicy
{
    public static (BreakSeverity Severity, DateTimeOffset SlaDueAt) Classify(
        BreakType breakType,
        long? internalAmountVnd,
        long? externalAmountVnd,
        DateTimeOffset referenceTime)
    {
        var diff = Math.Abs((internalAmountVnd ?? 0L) - (externalAmountVnd ?? 0L));
        return breakType switch
        {
            BreakType.MISSING_LEDGER_POSTING => (BreakSeverity.CRITICAL, referenceTime.AddHours(4)),
            BreakType.AMOUNT_MISMATCH when diff >= 10_000_000L => (BreakSeverity.CRITICAL, referenceTime.AddHours(4)),
            BreakType.AMOUNT_MISMATCH => (BreakSeverity.HIGH, referenceTime.AddHours(12)),
            BreakType.STATUS_MISMATCH => (BreakSeverity.HIGH, referenceTime.AddHours(12)),
            BreakType.DUPLICATE_EXTERNAL => (BreakSeverity.HIGH, referenceTime.AddHours(12)),
            BreakType.DUPLICATE_INTERNAL => (BreakSeverity.HIGH, referenceTime.AddHours(12)),
            BreakType.MISSING_INTERNAL => (BreakSeverity.MEDIUM, referenceTime.AddHours(24)),
            BreakType.MISSING_EXTERNAL => (BreakSeverity.MEDIUM, referenceTime.AddHours(24)),
            _ => (BreakSeverity.LOW, referenceTime.AddHours(48))
        };
    }
}

public static class StatementCsvParser
{
    public static IReadOnlyList<ExternalStatementItem> ParseCsv(string csvContent)
    {
        if (string.IsNullOrWhiteSpace(csvContent))
        {
            throw new DomainValidationException("CSV statement content cannot be empty.");
        }

        var lines = csvContent
            .Replace("\r\n", "\n", StringComparison.Ordinal)
            .Split('\n', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);

        if (lines.Length == 0)
        {
            throw new DomainValidationException("CSV statement contains no rows.");
        }

        var items = new List<ExternalStatementItem>();
        var startIdx = 0;
        if (lines[0].Contains("externalRef", StringComparison.OrdinalIgnoreCase)
            && lines[0].Contains("transactionId", StringComparison.OrdinalIgnoreCase))
        {
            startIdx = 1;
        }

        for (var i = startIdx; i < lines.Length; i++)
        {
            var line = lines[i];
            if (string.IsNullOrWhiteSpace(line))
            {
                continue;
            }

            var cols = line.Split(',');
            if (cols.Length < 6)
            {
                throw new DomainValidationException($"CSV row {i + 1} must have 6 columns: externalRef,transactionId,amountVnd,currency,status,settledAt");
            }

            var externalRef = cols[0].Trim().Trim('"');
            var transactionId = cols[1].Trim().Trim('"');
            if (string.IsNullOrWhiteSpace(externalRef) || string.IsNullOrWhiteSpace(transactionId))
            {
                throw new DomainValidationException($"CSV row {i + 1} has empty externalRef or transactionId.");
            }

            if (!long.TryParse(cols[2].Trim().Trim('"'), NumberStyles.Integer, CultureInfo.InvariantCulture, out var amountVnd) || amountVnd < 0)
            {
                throw new DomainValidationException($"CSV row {i + 1} has invalid amountVnd '{cols[2]}'.");
            }

            var currency = string.IsNullOrWhiteSpace(cols[3]) ? "VND" : cols[3].Trim().Trim('"').ToUpperInvariant();
            var status = cols[4].Trim().Trim('"').ToUpperInvariant();
            if (!DateTimeOffset.TryParse(cols[5].Trim().Trim('"'), CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var settledAt))
            {
                throw new DomainValidationException($"CSV row {i + 1} has invalid settledAt '{cols[5]}'.");
            }

            items.Add(new ExternalStatementItem(externalRef, transactionId, amountVnd, currency, status, settledAt.ToUniversalTime()));
        }

        return items;
    }
}

public static class ReconciliationMatchingEngine
{
    private static readonly JsonSerializerOptions CanonicalJsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        WriteIndented = false
    };

    public static ReconciliationMatchResult Reconcile(
        DateOnly businessDate,
        string partnerCode,
        bool dryRun,
        IReadOnlyList<InternalTransactionSnapshot> internalRecords,
        IReadOnlyList<ExternalStatementItem> externalRecords,
        DateTimeOffset referenceTime)
    {
        var parsedPartner = PartnerCodeParser.Parse(partnerCode).ToString();

        var sortedInternals = internalRecords
            .OrderBy(r => r.TransactionId, StringComparer.Ordinal)
            .ThenBy(r => r.NormalizedStatus, StringComparer.Ordinal)
            .ThenBy(r => r.AmountVnd)
            .ThenBy(r => r.LedgerPosted)
            .ToList();

        var sortedExternals = externalRecords
            .OrderBy(r => r.TransactionId, StringComparer.Ordinal)
            .ThenBy(r => r.ExternalRef, StringComparer.Ordinal)
            .ThenBy(r => r.AmountVnd)
            .ThenBy(r => r.NormalizedStatus, StringComparer.Ordinal)
            .ToList();

        var breaks = new List<ReconciliationBreakItem>();
        var primaryInternals = new Dictionary<string, InternalTransactionSnapshot>(StringComparer.Ordinal);
        foreach (var intl in sortedInternals)
        {
            if (!primaryInternals.TryAdd(intl.TransactionId, intl))
            {
                var (sev, sla) = BreakSlaPolicy.Classify(BreakType.DUPLICATE_INTERNAL, intl.AmountVnd, null, referenceTime);
                breaks.Add(new ReconciliationBreakItem(
                    intl.TransactionId,
                    null,
                    BreakType.DUPLICATE_INTERNAL,
                    sev,
                    intl.AmountVnd,
                    null,
                    "Duplicate internal transaction record detected",
                    sla));
            }
        }

        var primaryExternals = new Dictionary<string, ExternalStatementItem>(StringComparer.Ordinal);
        foreach (var ext in sortedExternals)
        {
            if (!primaryExternals.TryAdd(ext.TransactionId, ext))
            {
                primaryInternals.TryGetValue(ext.TransactionId, out var linkedInternal);
                var (sev, sla) = BreakSlaPolicy.Classify(
                    BreakType.DUPLICATE_EXTERNAL,
                    linkedInternal?.AmountVnd,
                    ext.AmountVnd,
                    referenceTime);
                breaks.Add(new ReconciliationBreakItem(
                    ext.TransactionId,
                    ext.ExternalRef,
                    BreakType.DUPLICATE_EXTERNAL,
                    sev,
                    linkedInternal?.AmountVnd,
                    ext.AmountVnd,
                    $"Duplicate external settlement record {ext.ExternalRef}",
                    sla));
            }
        }

        var allTxIds = primaryInternals.Keys
            .Union(primaryExternals.Keys, StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToList();

        var matchedIds = new List<string>();
        long totalMatchedAmountVnd = 0;

        foreach (var txId in allTxIds)
        {
            var hasInternal = primaryInternals.TryGetValue(txId, out var intl);
            var hasExternal = primaryExternals.TryGetValue(txId, out var ext);

            if (!hasInternal && hasExternal && ext is not null)
            {
                var (sev, sla) = BreakSlaPolicy.Classify(BreakType.MISSING_INTERNAL, null, ext.AmountVnd, referenceTime);
                breaks.Add(new ReconciliationBreakItem(
                    txId,
                    ext.ExternalRef,
                    BreakType.MISSING_INTERNAL,
                    sev,
                    null,
                    ext.AmountVnd,
                    $"External settlement {ext.ExternalRef} has no matching internal transaction",
                    sla));
                continue;
            }

            if (hasInternal && !hasExternal && intl is not null)
            {
                if (intl.IsCompleted)
                {
                    var (sev, sla) = BreakSlaPolicy.Classify(BreakType.MISSING_EXTERNAL, intl.AmountVnd, null, referenceTime);
                    breaks.Add(new ReconciliationBreakItem(
                        txId,
                        null,
                        BreakType.MISSING_EXTERNAL,
                        sev,
                        intl.AmountVnd,
                        null,
                        "Completed internal transaction missing from partner settlement statement",
                        sla));
                }

                continue;
            }

            if (intl is null || ext is null)
            {
                continue;
            }

            if (!string.Equals(intl.NormalizedStatus, ext.NormalizedStatus, StringComparison.Ordinal))
            {
                var (sev, sla) = BreakSlaPolicy.Classify(BreakType.STATUS_MISMATCH, intl.AmountVnd, ext.AmountVnd, referenceTime);
                breaks.Add(new ReconciliationBreakItem(
                    txId,
                    ext.ExternalRef,
                    BreakType.STATUS_MISMATCH,
                    sev,
                    intl.AmountVnd,
                    ext.AmountVnd,
                    $"Status mismatch: internal={intl.NormalizedStatus}, external={ext.NormalizedStatus}",
                    sla));
                continue;
            }

            if (intl.AmountVnd != ext.AmountVnd
                || !string.Equals(intl.Currency, ext.Currency, StringComparison.OrdinalIgnoreCase))
            {
                var (sev, sla) = BreakSlaPolicy.Classify(BreakType.AMOUNT_MISMATCH, intl.AmountVnd, ext.AmountVnd, referenceTime);
                breaks.Add(new ReconciliationBreakItem(
                    txId,
                    ext.ExternalRef,
                    BreakType.AMOUNT_MISMATCH,
                    sev,
                    intl.AmountVnd,
                    ext.AmountVnd,
                    $"Amount mismatch: internal={intl.AmountVnd} {intl.Currency}, external={ext.AmountVnd} {ext.Currency}",
                    sla));
                continue;
            }

            if (intl.IsCompleted && !intl.LedgerPosted)
            {
                var (sev, sla) = BreakSlaPolicy.Classify(BreakType.MISSING_LEDGER_POSTING, intl.AmountVnd, ext.AmountVnd, referenceTime);
                breaks.Add(new ReconciliationBreakItem(
                    txId,
                    ext.ExternalRef,
                    BreakType.MISSING_LEDGER_POSTING,
                    sev,
                    intl.AmountVnd,
                    ext.AmountVnd,
                    "Settled transaction matched with partner but missing posted ledger journal entry",
                    sla));
                continue;
            }

            if (intl.IsCompleted)
            {
                matchedIds.Add(txId);
                totalMatchedAmountVnd += intl.AmountVnd;
            }
        }

        var orderedBreaks = breaks
            .OrderBy(b => b.TransactionId, StringComparer.Ordinal)
            .ThenBy(b => b.BreakType.ToString(), StringComparer.Ordinal)
            .ThenBy(b => b.ExternalRef ?? string.Empty, StringComparer.Ordinal)
            .ToList();

        var reportModel = new
        {
            businessDate = businessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            partnerCode = parsedPartner,
            totalInternalCount = sortedInternals.Count,
            totalExternalCount = sortedExternals.Count,
            matchedCount = matchedIds.Count,
            breakCount = orderedBreaks.Count,
            totalMatchedAmountVnd,
            matchedTransactionIds = matchedIds,
            breaks = orderedBreaks.Select(b => new
            {
                transactionId = b.TransactionId,
                externalRef = b.ExternalRef,
                breakType = b.BreakType.ToString(),
                severity = b.Severity.ToString(),
                internalAmountVnd = b.InternalAmountVnd,
                externalAmountVnd = b.ExternalAmountVnd,
                details = b.Details
            }).ToList()
        };

        var reportJson = JsonSerializer.Serialize(reportModel, CanonicalJsonOptions);
        var reportCsv = BuildDeterministicCsv(businessDate, parsedPartner, matchedIds, orderedBreaks);
        var reportSha256 = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(reportJson)));

        return new ReconciliationMatchResult(
            businessDate,
            parsedPartner,
            dryRun,
            sortedInternals.Count,
            sortedExternals.Count,
            matchedIds.Count,
            orderedBreaks.Count,
            totalMatchedAmountVnd,
            matchedIds,
            orderedBreaks,
            reportJson,
            reportCsv,
            reportSha256);
    }

    private static string BuildDeterministicCsv(
        DateOnly businessDate,
        string partnerCode,
        IReadOnlyList<string> matchedIds,
        IReadOnlyList<ReconciliationBreakItem> orderedBreaks)
    {
        var sb = new StringBuilder();
        sb.Append("recordType,businessDate,partnerCode,transactionId,externalRef,breakType,severity,internalAmountVnd,externalAmountVnd,details\n");
        var dateStr = businessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

        foreach (var txId in matchedIds)
        {
            sb.Append($"MATCHED,{dateStr},{partnerCode},{EscapeCsv(txId)},,,,0,0,Matched\n");
        }

        foreach (var b in orderedBreaks)
        {
            sb.Append(
                $"BREAK,{dateStr},{partnerCode},{EscapeCsv(b.TransactionId)},{EscapeCsv(b.ExternalRef ?? string.Empty)},{b.BreakType},{b.Severity},{b.InternalAmountVnd?.ToString(CultureInfo.InvariantCulture) ?? string.Empty},{b.ExternalAmountVnd?.ToString(CultureInfo.InvariantCulture) ?? string.Empty},{EscapeCsv(b.Details)}\n");
        }

        return sb.ToString();
    }

    private static string EscapeCsv(string value)
    {
        if (value.Contains(',') || value.Contains('"') || value.Contains('\n'))
        {
            return "\"" + value.Replace("\"", "\"\"", StringComparison.Ordinal) + "\"";
        }

        return value;
    }
}