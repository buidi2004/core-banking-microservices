using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using FluentAssertions;
using LendingService.Application;
using LendingService.Infrastructure.Persistence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Npgsql;
using Respawn;
using Testcontainers.PostgreSql;

namespace LendingService.IntegrationTests;

public class LendingApiIntegrationTests : IAsyncLifetime
{
    private const string TestJwtSecret = "SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!";
    private PostgreSqlContainer? _pgContainer;
    private bool _dockerAvailable;

    public async Task InitializeAsync()
    {
        try
        {
            _pgContainer = new PostgreSqlBuilder("postgres:16-alpine")
                .WithDatabase("ewallet_lending_db")
                .WithUsername("lending_db_user")
                .WithPassword("LendingDb#Secure2026!")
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
    public async Task EndToEnd_ApiWorkflow_GoldenParity_Auth_Disburse_Repay_Settle_Cic()
    {
        var fakePayment = new FakePaymentInternalClient();
        using var factory = CreateFactory(useRealPostgres: _dockerAvailable, fakePayment);
        using var client = factory.CreateClient();

        // 1. Health, Metrics, Public /products
        var health = await client.GetAsync("/healthz");
        health.StatusCode.Should().Be(HttpStatusCode.OK);

        var metrics = await client.GetStringAsync("/metrics");
        metrics.Should().Contain("http_requests_received_total");

        var productsRes = await client.GetAsync("/api/v1/loans/products");
        productsRes.StatusCode.Should().Be(HttpStatusCode.OK);
        using var prodDoc = JsonDocument.Parse(await productsRes.Content.ReadAsStringAsync());
        prodDoc.RootElement.GetProperty("data").GetArrayLength().Should().Be(2);

        // 2. Auth enforcement (401 without internal key or JWT)
        var unauth = await client.GetAsync("/api/v1/loans");
        unauth.StatusCode.Should().Be(HttpStatusCode.Unauthorized);

        // 3. Apply loan with real signed HS256 PIN_TOKEN
        var pinToken = SignPinToken("golden-user-1");
        using var applyReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/loans/apply")
        {
            Content = JsonContent.Create(new
            {
                walletId = "wallet-golden-1",
                productType = "VAY_TIEU_DUNG_NHANH",
                amount = 15_000_000,
                termMonths = 6,
                purpose = "Tieu dung",
                pinToken
            })
        };
        applyReq.Headers.Add("X-Internal-Key", "test-internal-key");
        applyReq.Headers.Add("X-User-Id", "golden-user-1");
        var applyRes = await client.SendAsync(applyReq);
        applyRes.StatusCode.Should().Be(HttpStatusCode.OK, await applyRes.Content.ReadAsStringAsync());

        using var applyDoc = JsonDocument.Parse(await applyRes.Content.ReadAsStringAsync());
        var dataEl = applyDoc.RootElement.GetProperty("data");
        var loanId = dataEl.GetProperty("id").GetString()!;
        dataEl.GetProperty("status").GetString().Should().Be("PENDING_APPROVAL");
        dataEl.GetProperty("amount").GetDecimal().Should().Be(15_000_000m);
        dataEl.GetProperty("totalInterest").GetDecimal().Should().Be(630_000m);
        dataEl.GetProperty("monthlyPayment").GetDecimal().Should().Be(2_680_000m);

        // 4. Unauthorized role -> 403 FORBIDDEN; self-approve -> 403 MAKER_CHECKER_VIOLATION
        using var custApprove = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/loans/{loanId}/approve");
        custApprove.Headers.Add("X-Internal-Key", "test-internal-key");
        custApprove.Headers.Add("X-User-Id", "customer-1");
        custApprove.Headers.Add("X-User-Roles", "ROLE_USER");
        var custRes = await client.SendAsync(custApprove);
        custRes.StatusCode.Should().Be(HttpStatusCode.Forbidden);

        using var selfApprove = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/loans/{loanId}/approve");
        selfApprove.Headers.Add("X-Internal-Key", "test-internal-key");
        selfApprove.Headers.Add("X-User-Id", "golden-user-1");
        selfApprove.Headers.Add("X-User-Roles", "ROLE_TELLER");
        var selfRes = await client.SendAsync(selfApprove);
        selfRes.StatusCode.Should().Be(HttpStatusCode.Forbidden);

        // 5. Teller approve -> triggers payment disbursement once
        using var tellerApprove = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/loans/{loanId}/approve");
        tellerApprove.Headers.Add("X-Internal-Key", "test-internal-key");
        tellerApprove.Headers.Add("X-User-Id", "teller1");
        tellerApprove.Headers.Add("X-User-Roles", "ROLE_TELLER");
        var approvedRes = await client.SendAsync(tellerApprove);
        approvedRes.StatusCode.Should().Be(HttpStatusCode.OK);
        fakePayment.DisburseCalls.Should().Be(1);

        // 6. Schedule + Repay term 1 (idempotent replay) + Early Settle
        using var schedReq = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/loans/{loanId}/schedule");
        schedReq.Headers.Add("X-Internal-Key", "test-internal-key");
        schedReq.Headers.Add("X-User-Id", "golden-user-1");
        var schedRes = await client.SendAsync(schedReq);
        schedRes.StatusCode.Should().Be(HttpStatusCode.OK);
        using var schedDoc = JsonDocument.Parse(await schedRes.Content.ReadAsStringAsync());
        schedDoc.RootElement.GetProperty("data").GetProperty("schedule").GetArrayLength().Should().Be(6);

        for (var attempt = 0; attempt < 2; attempt++)
        {
            using var repayReq = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/loans/{loanId}/repay")
            {
                Content = JsonContent.Create(new { termNumber = 1, pinToken })
            };
            repayReq.Headers.Add("X-Internal-Key", "test-internal-key");
            repayReq.Headers.Add("X-User-Id", "golden-user-1");
            repayReq.Headers.Add("X-Idempotency-Key", "idem-http-repay-t1");
            var repayRes = await client.SendAsync(repayReq);
            repayRes.StatusCode.Should().Be(HttpStatusCode.OK);
        }

        fakePayment.RepayCalls.Should().Be(1);

        using var settleReq = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/loans/{loanId}/settle")
        {
            Content = JsonContent.Create(new { pinToken })
        };
        settleReq.Headers.Add("X-Internal-Key", "test-internal-key");
        settleReq.Headers.Add("X-User-Id", "golden-user-1");
        var settleRes = await client.SendAsync(settleReq);
        settleRes.StatusCode.Should().Be(HttpStatusCode.OK);
        using var settleDoc = JsonDocument.Parse(await settleRes.Content.ReadAsStringAsync());
        settleDoc.RootElement.GetProperty("data").GetProperty("paidAmount").GetDecimal().Should().Be(12_625_000m);
        settleDoc.RootElement.GetProperty("data").GetProperty("isFullyRepaid").GetBoolean().Should().BeTrue();

        // 7. CIC Admin report
        using var cicReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/loans/admin/cic-classify");
        cicReq.Headers.Add("X-Internal-Key", "test-internal-key");
        cicReq.Headers.Add("X-User-Roles", "ROLE_MANAGER");
        var cicRes = await client.SendAsync(cicReq);
        cicRes.StatusCode.Should().Be(HttpStatusCode.OK);

        // 8. Verify Respawn works cleanly when real Postgres container is active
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

    [Fact]
    public async Task ApplyLoan_AcceptsHs512PinTokenIssuedByIdentityService()
    {
        var fakePayment = new FakePaymentInternalClient();
        using var factory = CreateFactory(useRealPostgres: _dockerAvailable, fakePayment);
        using var client = factory.CreateClient();

        var pinToken = SignPinToken("golden-user-hs512", "HS512");
        using var applyReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/loans/apply")
        {
            Content = JsonContent.Create(new
            {
                walletId = "wallet-golden-hs512",
                productType = "VAY_TIEU_DUNG_NHANH",
                amount = 15_000_000,
                termMonths = 6,
                purpose = "Tieu dung",
                pinToken
            })
        };
        applyReq.Headers.Add("X-Internal-Key", "test-internal-key");
        applyReq.Headers.Add("X-User-Id", "golden-user-hs512");

        var applyRes = await client.SendAsync(applyReq);
        applyRes.StatusCode.Should().Be(HttpStatusCode.OK, await applyRes.Content.ReadAsStringAsync());
    }

    private WebApplicationFactory<Program> CreateFactory(bool useRealPostgres, FakePaymentInternalClient fakePayment)
    {
        Environment.SetEnvironmentVariable("KAFKA_ENABLED", "false");
        Environment.SetEnvironmentVariable("RISK_MODE", "off");
        Environment.SetEnvironmentVariable("INTERNAL_API_KEY", "test-internal-key");
        Environment.SetEnvironmentVariable("JWT_SECRET", TestJwtSecret);
        Environment.SetEnvironmentVariable("LENDING_AUTH_DISABLED", "false");
        Environment.SetEnvironmentVariable("LENDING_ALLOW_DEMO_TOKENS", "false");
        Environment.SetEnvironmentVariable("DATABASE_URL", useRealPostgres && _pgContainer is not null
            ? _pgContainer.GetConnectionString()
            : string.Empty);

        return new WebApplicationFactory<Program>().WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Testing");
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IPaymentInternalClient>();
                services.AddSingleton<IPaymentInternalClient>(fakePayment);
                if (!useRealPostgres)
                {
                    var dbName = $"lending-it-{Guid.NewGuid():N}";
                    services.RemoveAll<DbContextOptions<LendingDbContext>>();
                    services.AddDbContext<LendingDbContext>(opts => opts.UseInMemoryDatabase(dbName));
                }
            });
        });
    }

    private static string SignPinToken(string userId, string alg = "HS256")
    {
        static string B64Url(byte[] bytes)
            => Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');

        var header = B64Url(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new { alg, typ = "JWT" })));
        var exp = DateTimeOffset.UtcNow.AddMinutes(10).ToUnixTimeSeconds();
        var payloadObj = new
        {
            sub = userId,
            type = "PIN_TOKEN",
            scope = "TRANSACTION_AUTH",
            exp
        };
        var payload = B64Url(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(payloadObj)));
        var sigInput = Encoding.UTF8.GetBytes($"{header}.{payload}");
        var keyBytes = Encoding.UTF8.GetBytes(TestJwtSecret);
        var sigBytes = alg switch
        {
            "HS256" => HMACSHA256.HashData(keyBytes, sigInput),
            "HS384" => HMACSHA384.HashData(keyBytes, sigInput),
            "HS512" => HMACSHA512.HashData(keyBytes, sigInput),
            _ => throw new ArgumentOutOfRangeException(nameof(alg))
        };
        var sig = B64Url(sigBytes);
        return $"{header}.{payload}.{sig}";
    }

    private sealed class FakePaymentInternalClient : IPaymentInternalClient
    {
        public int DisburseCalls { get; private set; }
        public int RepayCalls { get; private set; }

        public Task<WalletLookupResult> GetWalletByUserIdAsync(string userId, string traceId, CancellationToken ct = default)
            => Task.FromResult(new WalletLookupResult(true, $"wallet-{userId}", userId, "VND", "ACTIVE"));

        public Task<InternalPaymentResult> DisburseToWalletAsync(
            string contractNumber,
            string userId,
            string walletId,
            long amountVnd,
            string idempotencyKey,
            string traceId,
            CancellationToken ct = default)
        {
            DisburseCalls++;
            return Task.FromResult(new InternalPaymentResult(true, $"tx-disb-{contractNumber}", "LN_DISB_1", walletId, 50_000_000, null, null));
        }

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
        {
            RepayCalls++;
            return Task.FromResult(new InternalPaymentResult(true, $"tx-repay-{contractNumber}", "LN_RPAY_1", walletId, 10_000_000, null, null));
        }
    }
}