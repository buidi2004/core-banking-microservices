using System.Text.Json;
using Confluent.Kafka;
using Microsoft.Extensions.Logging;
using ReconciliationService.Application;

namespace ReconciliationService.Infrastructure.Messaging;

public sealed class KafkaReconciliationOptions
{
    public bool Enabled { get; set; } = true;
    public string BootstrapServers { get; set; } = "localhost:9092";
    public string ConsumerGroupId { get; set; } = "reconciliation-service-group";
    public string TransactionLifecycleTopic { get; set; } = "banking.payment.transaction-lifecycle.v1";
    public string LedgerJournalPostedTopic { get; set; } = "banking.ledger.journal-posted.v1";
    public string CardAuthorizedTopic { get; set; } = "banking.card.authorized.v1";
    public string RunCompletedTopic { get; set; } = "banking.reconciliation.run-completed.v1";
    public string BreakOpenedTopic { get; set; } = "banking.reconciliation.break-opened.v1";
}

public sealed class KafkaReconciliationEventPublisher : IReconciliationEventPublisher, IDisposable
{
    private static readonly JsonSerializerOptions CamelJson = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    private readonly IProducer<string, string>? _producer;
    private readonly KafkaReconciliationOptions _options;
    private readonly ILogger<KafkaReconciliationEventPublisher> _logger;

    public KafkaReconciliationEventPublisher(
        KafkaReconciliationOptions options,
        ILogger<KafkaReconciliationEventPublisher> logger)
    {
        _options = options;
        _logger = logger;

        if (_options.Enabled && !string.IsNullOrWhiteSpace(_options.BootstrapServers))
        {
            var cfg = new ProducerConfig
            {
                BootstrapServers = _options.BootstrapServers,
                Acks = Acks.All,
                EnableIdempotence = true,
                MessageTimeoutMs = 5000
            };
            _producer = new ProducerBuilder<string, string>(cfg).Build();
        }
    }

    public async Task PublishRunCompletedAsync(
        KafkaEventEnvelope<ReconciliationRunCompletedPayload> envelope,
        CancellationToken ct = default)
    {
        await PublishAsync(_options.RunCompletedTopic, envelope.Payload.RunId, envelope, ct);
    }

    public async Task PublishBreakOpenedAsync(
        KafkaEventEnvelope<ReconciliationBreakOpenedPayload> envelope,
        CancellationToken ct = default)
    {
        await PublishAsync(_options.BreakOpenedTopic, envelope.Payload.BreakId, envelope, ct);
    }

    private async Task PublishAsync<T>(string topic, string key, KafkaEventEnvelope<T> envelope, CancellationToken ct)
    {
        if (_producer is null)
        {
            return;
        }

        var json = JsonSerializer.Serialize(envelope, CamelJson);
        try
        {
            await _producer.ProduceAsync(topic, new Message<string, string> { Key = key, Value = json }, ct);
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "Kafka publish failed for topic={Topic} key={Key}", topic, key);
        }
    }

    public void Dispose()
    {
        _producer?.Flush(TimeSpan.FromSeconds(2));
        _producer?.Dispose();
    }
}