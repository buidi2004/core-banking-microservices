using System.Text.Json;
using Confluent.Kafka;
using LendingService.Application;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Quartz;

namespace LendingService.Infrastructure.Messaging;

public sealed class KafkaLendingOptions
{
    public bool Enabled { get; set; } = true;
    public string BootstrapServers { get; set; } = "localhost:9092";
    public string ConsumerGroupId { get; set; } = "lending-service-group";
    public string TransactionLifecycleTopic { get; set; } = "banking.payment.transaction-lifecycle.v1";
}

public sealed class KafkaLoanEventPublisher : ILoanEventPublisher, IDisposable
{
    private static readonly JsonSerializerOptions CamelJson = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    private readonly IProducer<string, string>? _producer;
    private readonly ILogger<KafkaLoanEventPublisher> _logger;

    public KafkaLoanEventPublisher(KafkaLendingOptions options, ILogger<KafkaLoanEventPublisher> logger)
    {
        _logger = logger;
        if (options.Enabled && !string.IsNullOrWhiteSpace(options.BootstrapServers))
        {
            _producer = new ProducerBuilder<string, string>(new ProducerConfig
            {
                BootstrapServers = options.BootstrapServers,
                Acks = Acks.All,
                EnableIdempotence = true,
                MessageTimeoutMs = 5000
            }).Build();
        }
    }

    public async Task PublishLoanEventAsync(
        string topic,
        string partitionKey,
        KafkaEventEnvelope<LoanLifecycleEventPayload> envelope,
        CancellationToken ct = default)
    {
        if (_producer is null)
        {
            return;
        }

        var json = JsonSerializer.Serialize(envelope, CamelJson);
        try
        {
            await _producer.ProduceAsync(topic, new Message<string, string> { Key = partitionKey, Value = json }, ct);
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "Kafka publish failed for topic={Topic} key={Key}", topic, partitionKey);
        }
    }

    public void Dispose()
    {
        _producer?.Flush(TimeSpan.FromSeconds(2));
        _producer?.Dispose();
    }
}

public sealed class KafkaPaymentLifecycleConsumer(
    IServiceScopeFactory scopeFactory,
    KafkaLendingOptions options,
    ILogger<KafkaPaymentLifecycleConsumer> logger) : BackgroundService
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
        consumer.Subscribe(options.TransactionLifecycleTopic);

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                var cr = consumer.Consume(TimeSpan.FromMilliseconds(500));
                if (cr is null || string.IsNullOrWhiteSpace(cr.Message?.Value))
                {
                    continue;
                }

                ProcessAsync(cr.Message.Value, stoppingToken).GetAwaiter().GetResult();
                consumer.Commit(cr);
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch (ConsumeException ex)
            {
                logger.LogWarning("Kafka lending consume error: {Reason}", ex.Error.Reason);
                Thread.Sleep(1000);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Unhandled lending Kafka error");
                Thread.Sleep(1000);
            }
        }

        consumer.Close();
    }

    private async Task ProcessAsync(string rawJson, CancellationToken ct)
    {
        using var doc = JsonDocument.Parse(rawJson);
        var root = doc.RootElement;
        var eventId = root.TryGetProperty("eventId", out var eid) ? eid.GetString() : null;
        var payload = root.TryGetProperty("payload", out var p) && p.ValueKind == JsonValueKind.Object ? p : root;

        var txId = payload.TryGetProperty("transactionId", out var t) ? t.GetString() : null;
        var status = payload.TryGetProperty("status", out var s) ? s.GetString() : null;
        if (string.IsNullOrWhiteSpace(txId) || string.IsNullOrWhiteSpace(status))
        {
            return;
        }

        using var scope = scopeFactory.CreateScope();
        var svc = scope.ServiceProvider.GetRequiredService<LendingAppService>();
        await svc.HandlePaymentLifecycleEventAsync(eventId ?? $"{txId}:{status}", txId, status, ct);
    }
}

[DisallowConcurrentExecution]
public sealed class DailyAccrualAndCicJob(
    IServiceScopeFactory scopeFactory,
    ILogger<DailyAccrualAndCicJob> logger) : IJob
{
    public async Task Execute(IJobExecutionContext context)
    {
        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        using var scope = scopeFactory.CreateScope();
        var svc = scope.ServiceProvider.GetRequiredService<LendingAppService>();
        try
        {
            await svc.RunDailyAccrualAndCicAsync(today, $"cic-{today:yyyyMMdd}", context.CancellationToken);
        }
        catch (Exception ex)
        {
            logger.LogWarning(ex, "Daily lending accrual/CIC job failed for {Date}", today);
        }
    }
}