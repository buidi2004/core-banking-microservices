using FluentAssertions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using NSubstitute;
using ReconciliationService.Application;
using ReconciliationService.Domain;
using ReconciliationService.Infrastructure.Messaging;

namespace ReconciliationService.UnitTests;

public class ReconciliationCardKafkaTests
{
    [Fact]
    public async Task ProcessCardAuthorizedMessage_IngestsApprovedAndSkipsDeclined()
    {
        var repo = Substitute.For<IReconciliationRepository>();
        var pub = Substitute.For<IReconciliationEventPublisher>();
        repo.TryMarkEventProcessedAsync("evt-card-recon-1", "banking.payment.transaction-lifecycle.v1", Arg.Any<DateTimeOffset>(), Arg.Any<CancellationToken>())
            .Returns(true);

        var services = new ServiceCollection();
        services.AddSingleton(repo);
        services.AddSingleton(pub);
        services.AddScoped<ReconciliationAppService>();
        using var provider = services.BuildServiceProvider();

        var options = new KafkaReconciliationOptions();
        var consumer = new KafkaReconciliationConsumer(
            provider.GetRequiredService<IServiceScopeFactory>(),
            options,
            NullLogger<KafkaReconciliationConsumer>.Instance);

        var approvedJson = """
        {
          "eventId": "evt-card-recon-1",
          "topic": "banking.card.authorized.v1",
          "payload": {
            "authorizationId": "auth-recon-1",
            "cardId": "card-1",
            "amountVnd": "450000",
            "currency": "VND",
            "approved": true,
            "authorizedAt": "2026-12-04T05:00:00Z"
          }
        }
        """;

        await consumer.ProcessMessageAsync(options.CardAuthorizedTopic, approvedJson, CancellationToken.None);

        await repo.Received(1).UpsertInternalTransactionFromLifecycleAsync(
            "auth-recon-1",
            new DateOnly(2026, 12, 4),
            450_000,
            "VND",
            "COMPLETED",
            Arg.Any<DateTimeOffset>(),
            Arg.Any<CancellationToken>());

        var declinedJson = """
        {
          "eventId": "evt-card-recon-declined",
          "topic": "banking.card.authorized.v1",
          "payload": {
            "authorizationId": "auth-recon-dec",
            "amountVnd": "450000",
            "approved": false
          }
        }
        """;

        await consumer.ProcessMessageAsync(options.CardAuthorizedTopic, declinedJson, CancellationToken.None);

        await repo.DidNotReceive().UpsertInternalTransactionFromLifecycleAsync(
            "auth-recon-dec",
            Arg.Any<DateOnly>(),
            Arg.Any<long>(),
            Arg.Any<string>(),
            Arg.Any<string>(),
            Arg.Any<DateTimeOffset>(),
            Arg.Any<CancellationToken>());
    }
}
