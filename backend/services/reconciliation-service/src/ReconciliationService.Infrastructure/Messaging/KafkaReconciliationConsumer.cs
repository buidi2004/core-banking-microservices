using System.Globalization;
using System.Text.Json;
using Confluent.Kafka;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using ReconciliationService.Application;

namespace ReconciliationService.Infrastructure.Messaging;

public sealed class KafkaReconciliationConsumer(
    IServiceScopeFactory scopeFactory,
    KafkaReconciliationOptions options,
    ILogger<KafkaReconciliationConsumer> logger) : BackgroundService
{
    protected override Task ExecuteAsync(CancellationToken stoppingToken)
    {
        if (!options.Enabled || string.IsNullOrWhiteSpace(options.BootstrapServers))
        {
            return Task.CompletedTask;
        }

        return Task.Run(() => ConsumeLoop(stoppingToken), stoppingToken);
    }

    private void ConsumeLoop(CancellationToken stoppingToken)
    {
        var cfg = new ConsumerConfig
        {
            BootstrapServers = options.BootstrapServers,
            GroupId = options.ConsumerGroupId,
            AutoOffsetReset = AutoOffsetReset.Earliest,
            EnableAutoCommit = false,
            AllowAutoCreateTopics = true
        };

        using var consumer = new ConsumerBuilder<string, string>(cfg).Build();
        consumer.Subscribe([options.TransactionLifecycleTopic, options.LedgerJournalPostedTopic, options.CardAuthorizedTopic]);
        logger.LogInformation(
            "Subscribed to Kafka topics: {Topic1}, {Topic2}, {Topic3}",
            options.TransactionLifecycleTopic,
            options.LedgerJournalPostedTopic,
            options.CardAuthorizedTopic);

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                var cr = consumer.Consume(TimeSpan.FromMilliseconds(500));
                if (cr is null || string.IsNullOrWhiteSpace(cr.Message?.Value))
                {
                    continue;
                }

                ProcessMessageAsync(cr.Topic, cr.Message.Value, stoppingToken).GetAwaiter().GetResult();
                consumer.Commit(cr);
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch (ConsumeException ex)
            {
                logger.LogWarning("Kafka consume error: {Reason}", ex.Error.Reason);
                Thread.Sleep(1000);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Unhandled error processing Kafka message");
                Thread.Sleep(1000);
            }
        }

        consumer.Close();
    }

    public async Task ProcessMessageAsync(string topic, string rawJson, CancellationToken ct)
    {
        using var doc = JsonDocument.Parse(rawJson);
        var root = doc.RootElement;

        var envelopeEventId = root.TryGetProperty("eventId", out var eid) ? eid.GetString() : null;
        var payload = root.TryGetProperty("payload", out var p) && p.ValueKind == JsonValueKind.Object ? p : root;

        using var scope = scopeFactory.CreateScope();
        var appService = scope.ServiceProvider.GetRequiredService<ReconciliationAppService>();

        if (topic == options.TransactionLifecycleTopic)
        {
            var txId = GetString(payload, "transactionId");
            if (string.IsNullOrWhiteSpace(txId))
            {
                return;
            }

            var status = GetString(payload, "status") ?? "COMPLETED";
            if (string.Equals(status, "INITIATED", StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            var eventId = envelopeEventId ?? GetString(payload, "eventId") ?? $"{txId}:{status}";
            var amountVnd = ParseAmountVnd(payload, "amount");
            var currency = GetString(payload, "currency") ?? "VND";
            var occurredAt = ParseTimestamp(payload, "occurredAt", root);

            await appService.IngestTransactionLifecycleAsync(
                eventId,
                txId,
                amountVnd,
                currency,
                status,
                occurredAt,
                ct);
        }
        else if (topic == options.LedgerJournalPostedTopic)
        {
            var txId = GetString(payload, "transactionId");
            var journalEntryId = GetString(payload, "journalEntryId");
            if (string.IsNullOrWhiteSpace(txId) || string.IsNullOrWhiteSpace(journalEntryId))
            {
                return;
            }

            var eventId = envelopeEventId ?? journalEntryId;
            var entryDate = GetString(payload, "entryDate") ?? DateOnly.FromDateTime(DateTime.UtcNow).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            var totalAmount = ParseAmountVnd(payload, "totalAmount");
            var currency = GetString(payload, "currency") ?? "VND";
            var status = GetString(payload, "status") ?? "POSTED";
            var postedAt = ParseTimestamp(payload, "postedAt", root);

            await appService.IngestLedgerJournalPostedAsync(
                eventId,
                txId,
                journalEntryId,
                entryDate,
                totalAmount,
                currency,
                status,
                postedAt,
                ct);
        }
        else if (topic == options.CardAuthorizedTopic)
        {
            if (payload.TryGetProperty("approved", out var appEl) && appEl.ValueKind == JsonValueKind.False)
            {
                return;
            }

            var authId = GetString(payload, "authorizationId") ?? GetString(payload, "transactionId");
            if (string.IsNullOrWhiteSpace(authId))
            {
                return;
            }

            var eventId = envelopeEventId ?? authId;
            var amountVnd = ParseAmountVnd(payload, "amountVnd");
            if (amountVnd <= 0)
            {
                amountVnd = ParseAmountVnd(payload, "amount");
            }
            var currency = GetString(payload, "currency") ?? "VND";
            var occurredAt = ParseTimestamp(payload, "authorizedAt", root);

            await appService.IngestTransactionLifecycleAsync(
                eventId,
                authId,
                amountVnd,
                currency,
                "COMPLETED",
                occurredAt,
                ct);
        }
    }

    private static string? GetString(JsonElement el, string prop)
        => el.TryGetProperty(prop, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;

    private static long ParseAmountVnd(JsonElement el, string prop)
    {
        if (!el.TryGetProperty(prop, out var v))
        {
            return 0;
        }

        if (v.ValueKind == JsonValueKind.Number && v.TryGetDecimal(out var decVal))
        {
            return (long)Math.Round(decVal, 0, MidpointRounding.AwayFromZero);
        }

        if (v.ValueKind == JsonValueKind.String
            && decimal.TryParse(v.GetString(), NumberStyles.Any, CultureInfo.InvariantCulture, out var strDec))
        {
            return (long)Math.Round(strDec, 0, MidpointRounding.AwayFromZero);
        }

        return 0;
    }

    private static DateTimeOffset ParseTimestamp(JsonElement payload, string prop, JsonElement root)
    {
        var raw = GetString(payload, prop) ?? GetString(root, "timestamp");
        if (!string.IsNullOrWhiteSpace(raw)
            && DateTimeOffset.TryParse(raw, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var parsed))
        {
            return parsed.ToUniversalTime();
        }

        if (payload.TryGetProperty(prop, out var numEl) && numEl.ValueKind == JsonValueKind.Number && numEl.TryGetDecimal(out var epochSec))
        {
            var seconds = (long)Math.Truncate(epochSec);
            return DateTimeOffset.FromUnixTimeSeconds(seconds);
        }

        return DateTimeOffset.UtcNow;
    }
}