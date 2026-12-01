using System.Net.Http.Json;
using System.Text.Json;
using LendingService.Application;
using LendingService.Domain;
using Microsoft.Extensions.Logging;

namespace LendingService.Infrastructure.Clients;

public sealed class DualRunOptions
{
    public bool Enabled { get; set; }
    public int TimeoutMs { get; set; } = 500;
}

public sealed class PaymentDualRunScheduleComparer(
    HttpClient httpClient,
    PaymentClientOptions paymentOptions,
    DualRunOptions options,
    ILogger<PaymentDualRunScheduleComparer> logger,
    IDualRunMetricsRecorder? metrics = null) : IDualRunScheduleComparer
{
    public async Task CompareApplyScheduleAsync(
        string contractNumber,
        string productType,
        decimal principalVnd,
        int termMonths,
        AmortizationScheduleResult csharpSchedule,
        string traceId,
        CancellationToken ct = default)
    {
        if (!options.Enabled)
        {
            return;
        }

        try
        {
            using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
            timeoutCts.CancelAfter(new TimeSpan(0, 0, 0, 0, Math.Clamp(options.TimeoutMs, 50, 10_000)));

            var amountLong = (long)Math.Round(principalVnd, 0, MidpointRounding.AwayFromZero);
            using var req = new HttpRequestMessage(HttpMethod.Post, "/api/v1/internal/payments/lending/shadow-schedule")
            {
                Content = JsonContent.Create(new
                {
                    productType,
                    amountVnd = amountLong,
                    termMonths
                })
            };
            req.Headers.Add("X-Internal-Key", paymentOptions.InternalApiKey);
            req.Headers.Add("X-Trace-Id", traceId);

            using var res = await httpClient.SendAsync(req, timeoutCts.Token);
            var raw = await res.Content.ReadAsStringAsync(timeoutCts.Token);
            if (!res.IsSuccessStatusCode || string.IsNullOrWhiteSpace(raw))
            {
                logger.LogWarning(
                    "LENDING_DUAL_RUN_ERROR contract={ContractNumber} productType={ProductType} httpStatus={StatusCode} traceId={TraceId}",
                    contractNumber,
                    productType,
                    (int)res.StatusCode,
                    traceId);
                metrics?.RecordScheduleComparison("error", productType);
                return;
            }

            using var doc = JsonDocument.Parse(raw);
            if (!doc.RootElement.TryGetProperty("data", out var data) || data.ValueKind != JsonValueKind.Object)
            {
                logger.LogWarning(
                    "LENDING_DUAL_RUN_ERROR contract={ContractNumber} productType={ProductType} reason=missing_data traceId={TraceId}",
                    contractNumber,
                    productType,
                    traceId);
                metrics?.RecordScheduleComparison("error", productType);
                return;
            }

            var javaInterest = data.TryGetProperty("totalInterestVnd", out var jIntEl) ? jIntEl.GetInt64() : -1L;
            var javaTotal = data.TryGetProperty("totalRepaymentVnd", out var jTotEl) ? jTotEl.GetInt64() : -1L;
            var javaFirst = data.TryGetProperty("firstMonthlyPaymentVnd", out var jFirstEl) ? jFirstEl.GetInt64() : -1L;

            var csInterest = (long)Math.Round(csharpSchedule.TotalInterest, 0, MidpointRounding.AwayFromZero);
            var csTotal = (long)Math.Round(csharpSchedule.TotalRepayment, 0, MidpointRounding.AwayFromZero);
            var csFirst = (long)Math.Round(csharpSchedule.FirstMonthlyPayment, 0, MidpointRounding.AwayFromZero);

            var itemDiffs = 0;
            if (data.TryGetProperty("items", out var jItems) && jItems.ValueKind == JsonValueKind.Array)
            {
                var javaCount = jItems.GetArrayLength();
                if (javaCount != csharpSchedule.Items.Count)
                {
                    itemDiffs++;
                }
                else
                {
                    for (var i = 0; i < javaCount; i++)
                    {
                        var jItem = jItems[i];
                        var cItem = csharpSchedule.Items[i];
                        if (jItem.GetProperty("termNumber").GetInt32() != cItem.TermNumber
                            || jItem.GetProperty("principalVnd").GetInt64() != (long)Math.Round(cItem.PrincipalAmount, 0, MidpointRounding.AwayFromZero)
                            || jItem.GetProperty("interestVnd").GetInt64() != (long)Math.Round(cItem.InterestAmount, 0, MidpointRounding.AwayFromZero)
                            || jItem.GetProperty("totalVnd").GetInt64() != (long)Math.Round(cItem.TotalAmount, 0, MidpointRounding.AwayFromZero)
                            || jItem.GetProperty("remainingBalanceVnd").GetInt64() != (long)Math.Round(cItem.RemainingBalance, 0, MidpointRounding.AwayFromZero))
                        {
                            itemDiffs++;
                        }
                    }
                }
            }
            else
            {
                itemDiffs++;
            }

            if (javaInterest == csInterest && javaTotal == csTotal && javaFirst == csFirst && itemDiffs == 0)
            {
                logger.LogInformation(
                    "LENDING_DUAL_RUN_MATCH contract={ContractNumber} productType={ProductType} principalVnd={PrincipalVnd} terms={TermMonths} totalInterestVnd={TotalInterestVnd} firstPaymentVnd={FirstPaymentVnd} traceId={TraceId}",
                    contractNumber,
                    productType,
                    amountLong,
                    termMonths,
                    csInterest,
                    csFirst,
                    traceId);
                metrics?.RecordScheduleComparison("match", productType);
            }
            else
            {
                logger.LogWarning(
                    "LENDING_DUAL_RUN_DIFF contract={ContractNumber} productType={ProductType} csharpInterestVnd={CsharpInterest} javaInterestVnd={JavaInterest} csharpFirstPaymentVnd={CsharpFirst} javaFirstPaymentVnd={JavaFirst} itemDiffs={ItemDiffs} traceId={TraceId}",
                    contractNumber,
                    productType,
                    csInterest,
                    javaInterest,
                    csFirst,
                    javaFirst,
                    itemDiffs,
                    traceId);
                metrics?.RecordScheduleComparison("mismatch", productType);
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException || !ct.IsCancellationRequested)
        {
            logger.LogWarning(
                ex,
                "LENDING_DUAL_RUN_ERROR contract={ContractNumber} productType={ProductType} traceId={TraceId}",
                contractNumber,
                productType,
                traceId);
            metrics?.RecordScheduleComparison("error", productType);
        }
    }
}