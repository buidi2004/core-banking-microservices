using System.Net.Http.Json;
using System.Text.Json;
using LendingService.Application;

namespace LendingService.Infrastructure.Clients;

public sealed class PaymentClientOptions
{
    public string BaseUrl { get; set; } = "http://localhost:8083";
    public string InternalApiKey { get; set; } = "senhong-internal-chatbot-key-2026";
}

public sealed class PaymentServiceHttpClient(
    HttpClient httpClient,
    PaymentClientOptions options) : IPaymentInternalClient
{
    private static readonly JsonSerializerOptions JsonOpts = new() { PropertyNameCaseInsensitive = true };

    public async Task<WalletLookupResult> GetWalletByUserIdAsync(string userId, string traceId, CancellationToken ct = default)
    {
        using var req = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/internal/payments/wallets/by-user/{Uri.EscapeDataString(userId)}");
        req.Headers.Add("X-Internal-Key", options.InternalApiKey);
        req.Headers.Add("X-Trace-Id", traceId);

        using var res = await httpClient.SendAsync(req, ct);
        var body = await res.Content.ReadAsStringAsync(ct);
        if (!res.IsSuccessStatusCode)
        {
            return new WalletLookupResult(false, null, userId, "VND", null);
        }

        using var doc = JsonDocument.Parse(body);
        if (!doc.RootElement.TryGetProperty("data", out var data) || data.ValueKind != JsonValueKind.Object)
        {
            return new WalletLookupResult(false, null, userId, "VND", null);
        }

        return new WalletLookupResult(
            data.TryGetProperty("found", out var f) && f.GetBoolean(),
            data.TryGetProperty("walletId", out var w) ? w.GetString() : null,
            data.TryGetProperty("userId", out var u) ? u.GetString() : userId,
            data.TryGetProperty("currency", out var c) ? c.GetString() : "VND",
            data.TryGetProperty("status", out var s) ? s.GetString() : null);
    }

    public Task<InternalPaymentResult> DisburseToWalletAsync(
        string contractNumber,
        string userId,
        string walletId,
        long amountVnd,
        string idempotencyKey,
        string traceId,
        CancellationToken ct = default)
        => PostInternalPaymentAsync(
            "/api/v1/internal/payments/lending/disburse",
            new
            {
                contractNumber,
                userId,
                walletId,
                amountVnd,
                currency = "VND",
                idempotencyKey,
                note = $"Giải ngân khoản vay {contractNumber}"
            },
            idempotencyKey,
            traceId,
            ct);

    public Task<InternalPaymentResult> CollectRepaymentAsync(
        string contractNumber,
        string userId,
        string walletId,
        long amountVnd,
        long feeVnd,
        string repaymentType,
        string idempotencyKey,
        string traceId,
        string note,
        CancellationToken ct = default)
        => PostInternalPaymentAsync(
            "/api/v1/internal/payments/lending/repay",
            new
            {
                contractNumber,
                userId,
                walletId,
                amountVnd,
                feeVnd,
                repaymentType,
                currency = "VND",
                idempotencyKey,
                note
            },
            idempotencyKey,
            traceId,
            ct);

    private async Task<InternalPaymentResult> PostInternalPaymentAsync(
        string path,
        object payload,
        string idempotencyKey,
        string traceId,
        CancellationToken ct)
    {
        using var req = new HttpRequestMessage(HttpMethod.Post, path)
        {
            Content = JsonContent.Create(payload)
        };
        req.Headers.Add("X-Internal-Key", options.InternalApiKey);
        req.Headers.Add("X-Idempotency-Key", idempotencyKey);
        req.Headers.Add("X-Trace-Id", traceId);

        using var res = await httpClient.SendAsync(req, ct);
        var raw = await res.Content.ReadAsStringAsync(ct);
        using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(raw) ? "{}" : raw);
        var root = doc.RootElement;

        var success = root.TryGetProperty("success", out var suc) && suc.GetBoolean();
        if (!res.IsSuccessStatusCode || !success)
        {
            var errCode = root.TryGetProperty("errorCode", out var ec) ? ec.GetString() : "PAYMENT_ERROR";
            var errMsg = root.TryGetProperty("message", out var msg) ? msg.GetString() : $"HTTP {(int)res.StatusCode}";
            return new InternalPaymentResult(false, null, null, null, null, errCode, errMsg);
        }

        var data = root.TryGetProperty("data", out var d) ? d : default;
        var parsed = data.ValueKind == JsonValueKind.Object
            ? JsonSerializer.Deserialize<InternalPaymentDto>(data.GetRawText(), JsonOpts)
            : null;

        return new InternalPaymentResult(
            true,
            parsed?.TransactionId,
            parsed?.TransactionCode,
            parsed?.WalletId,
            parsed?.BalanceAfter,
            null,
            null);
    }

    private sealed record InternalPaymentDto(
        string? TransactionId,
        string? TransactionCode,
        string? WalletId,
        long? BalanceAfter);
}