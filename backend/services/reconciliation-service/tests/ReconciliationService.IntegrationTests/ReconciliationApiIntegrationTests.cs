using System.Net;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using FluentAssertions;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Npgsql;
using ReconciliationService.Application;
using ReconciliationService.Infrastructure.Messaging;
using ReconciliationService.Infrastructure.Persistence;
using Respawn;
using Testcontainers.PostgreSql;

namespace ReconciliationService.IntegrationTests;

public class ReconciliationApiIntegrationTests : IAsyncLifetime
{
    private PostgreSqlContainer? _pgContainer;
    private bool _dockerAvailable;

    public async Task InitializeAsync()
    {
        try
        {
            _pgContainer = new PostgreSqlBuilder("postgres:16-alpine")
                .WithDatabase("ewallet_reconciliation_db")
                .WithUsername("reconciliation_db_user")
                .WithPassword("ReconDb#Secure2026!")
                .Build();
            await _pgContainer.StartAsync();
            _dockerAvailable = true;
        }
        catch
        {
            _dockerAvailable = false;
        }
    }

    public async Task DisposeAsync()
    {
        if (_pgContainer is not null)
        {
            await _pgContainer.DisposeAsync();
        }
    }

    [Fact]
    public async Task EndToEnd_ApiWorkflow_Auth_Import_Run_Report_And_BreakResolve()
    {
        using var factory = CreateFactory(useRealPostgres: _dockerAvailable);
        using var client = factory.CreateClient();

        // 1. Health & Metrics
        var health = await client.GetAsync("/healthz");
        health.StatusCode.Should().Be(HttpStatusCode.OK);

        var metrics = await client.GetStringAsync("/metrics");
        metrics.Should().Contain("http_requests_received_total");

        // 2. Auth & RBAC enforcement
        var unauth = await client.GetAsync("/api/v1/reconciliation/runs");
        unauth.StatusCode.Should().Be(HttpStatusCode.Unauthorized);

        using var customerReq = new HttpRequestMessage(HttpMethod.Get, "/api/v1/reconciliation/runs");
        customerReq.Headers.Add("X-Internal-Key", "test-internal-key");
        customerReq.Headers.Add("X-User-Role", "ROLE_CUSTOMER");
        var forbidden = await client.SendAsync(customerReq);
        forbidden.StatusCode.Should().Be(HttpStatusCode.Forbidden);

        // 3. Seed internal events via Kafka consumer processor (out-of-order + duplicate)
        using (var scope = factory.Services.CreateScope())
        {
            var svc = scope.ServiceProvider.GetRequiredService<ReconciliationAppService>();
            var occurred = DateTimeOffset.Parse("2026-11-30T09:00:00Z");

            await svc.IngestTransactionLifecycleAsync("evt-1", "TXN-1001", 250_000, "VND", "COMPLETED", occurred);
            await svc.IngestLedgerJournalPostedAsync("evt-j1", "TXN-1001", "JE-1", "2026-11-30", 250_000, "VND", "POSTED", occurred);
            // Duplicate event id ignored
            await svc.IngestLedgerJournalPostedAsync("evt-j1", "TXN-1001", "JE-1", "2026-11-30", 250_000, "VND", "POSTED", occurred);

            // Second transaction has amount mismatch
            await svc.IngestTransactionLifecycleAsync("evt-2", "TXN-1002", 500_000, "VND", "COMPLETED", occurred);
            await svc.IngestLedgerJournalPostedAsync("evt-j2", "TXN-1002", "JE-2", "2026-11-30", 500_000, "VND", "POSTED", occurred);
        }

        // 4. Import CSV statement
        const string csv = """
            externalRef,transactionId,amountVnd,currency,status,settledAt
            EXT-A1,TXN-1001,250000,VND,COMPLETED,2026-11-30T10:00:00Z
            EXT-A2,TXN-1002,490000,VND,COMPLETED,2026-11-30T10:05:00Z
            """;
        using var importReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/reconciliation/statements/import?partnerCode=NAPAS_MOCK&businessDate=2026-11-30")
        {
            Content = new StringContent(csv, Encoding.UTF8, "text/csv")
        };
        importReq.Headers.Add("X-Internal-Key", "test-internal-key");
        importReq.Headers.Add("X-User-Role", "ROLE_ADMIN");
        importReq.Headers.Add("X-User-Id", "ops1");
        var importRes = await client.SendAsync(importReq);
        importRes.StatusCode.Should().Be(HttpStatusCode.OK);

        // 5. Trigger DryRun then Live Run and verify byte-for-byte identical report
        var dryJson = await PostAuthedJson(client, "/api/v1/reconciliation/runs", new { partnerCode = "NAPAS_MOCK", businessDate = "2026-11-30", dryRun = true });
        var dryRunId = dryJson.RootElement.GetProperty("data").GetProperty("runId").GetString()!;
        var drySha = dryJson.RootElement.GetProperty("data").GetProperty("reportSha256").GetString()!;

        var liveJson = await PostAuthedJson(client, "/api/v1/reconciliation/runs", new { partnerCode = "NAPAS_MOCK", businessDate = "2026-11-30", dryRun = false });
        var liveRunId = liveJson.RootElement.GetProperty("data").GetProperty("runId").GetString()!;
        var liveSha = liveJson.RootElement.GetProperty("data").GetProperty("reportSha256").GetString()!;

        liveSha.Should().Be(drySha);

        var rep1 = await GetAuthedJson(client, $"/api/v1/reconciliation/runs/{dryRunId}/report?format=json");
        var rep2 = await GetAuthedJson(client, $"/api/v1/reconciliation/runs/{liveRunId}/report?format=json");
        rep1.RootElement.GetProperty("data").GetProperty("rawContent").GetString()
            .Should().Be(rep2.RootElement.GetProperty("data").GetProperty("rawContent").GetString());

        // 6. List breaks and resolve via dry-run adjustment + resolve
        var breaksJson = await GetAuthedJson(client, "/api/v1/reconciliation/breaks?status=OPEN");
        var breakArr = breaksJson.RootElement.GetProperty("data");
        breakArr.GetArrayLength().Should().Be(1);
        var breakId = breakArr[0].GetProperty("breakId").GetString()!;

        var dryAdj = await PostAuthedJson(client, $"/api/v1/reconciliation/breaks/{breakId}/resolve", new
        {
            action = "ADJUST_DRY_RUN",
            owner = "ops2",
            resolutionNote = "Fee difference 10,000 VND"
        });
        dryAdj.RootElement.GetProperty("data").GetProperty("adjustmentDryRunPreview").GetString().Should().Contain("-10000");

        var resolved = await PostAuthedJson(client, $"/api/v1/reconciliation/breaks/{breakId}/resolve", new
        {
            action = "RESOLVE",
            resolutionNote = "Verified NAPAS clearing fee"
        });
        resolved.RootElement.GetProperty("data").GetProperty("status").GetString().Should().Be("RESOLVED");

        // 7. Verify Respawn works cleanly when real Postgres container is active
        if (_dockerAvailable && _pgContainer is not null)
        {
            await using var conn = new NpgsqlConnection(_pgContainer.GetConnectionString());
            await conn.OpenAsync();
            var respawner = await Respawner.CreateAsync(conn, new RespawnerOptions
            {
                DbAdapter = DbAdapter.Postgres,
                SchemasToInclude = ["public"],
                TablesToIgnore = ["__EFMigrationsHistory"]
            });
            await respawner.ResetAsync(conn);
        }
    }

    private WebApplicationFactory<Program> CreateFactory(bool useRealPostgres)
    {
        Environment.SetEnvironmentVariable("KAFKA_ENABLED", "false");
        Environment.SetEnvironmentVariable("INTERNAL_API_KEY", "test-internal-key");
        Environment.SetEnvironmentVariable("RECON_AUTH_DISABLED", "false");
        Environment.SetEnvironmentVariable("DATABASE_URL", useRealPostgres && _pgContainer is not null
            ? _pgContainer.GetConnectionString()
            : string.Empty);

        return new WebApplicationFactory<Program>().WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Testing");
            if (!useRealPostgres)
            {
                var dbName = $"recon-it-{Guid.NewGuid():N}";
                builder.ConfigureServices(services =>
                {
                    services.RemoveAll<DbContextOptions<ReconciliationDbContext>>();
                    services.AddDbContext<ReconciliationDbContext>(opts => opts.UseInMemoryDatabase(dbName));
                });
            }
        });
    }

    private static async Task<JsonDocument> PostAuthedJson(HttpClient client, string path, object body)
    {
        using var req = new HttpRequestMessage(HttpMethod.Post, path)
        {
            Content = JsonContent.Create(body)
        };
        req.Headers.Add("X-Internal-Key", "test-internal-key");
        req.Headers.Add("X-User-Role", "ROLE_ADMIN");
        req.Headers.Add("X-User-Id", "ops1");
        var res = await client.SendAsync(req);
        res.StatusCode.Should().Be(HttpStatusCode.OK, await res.Content.ReadAsStringAsync());
        return JsonDocument.Parse(await res.Content.ReadAsStringAsync());
    }

    private static async Task<JsonDocument> GetAuthedJson(HttpClient client, string path)
    {
        using var req = new HttpRequestMessage(HttpMethod.Get, path);
        req.Headers.Add("X-Internal-Key", "test-internal-key");
        req.Headers.Add("X-User-Role", "ROLE_ADMIN");
        var res = await client.SendAsync(req);
        res.StatusCode.Should().Be(HttpStatusCode.OK, await res.Content.ReadAsStringAsync());
        return JsonDocument.Parse(await res.Content.ReadAsStringAsync());
    }
}