using System.Diagnostics;
using System.Globalization;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;
using Prometheus;
using Quartz;
using ReconciliationService.Api;
using ReconciliationService.Application;
using ReconciliationService.Domain;
using ReconciliationService.Infrastructure.Messaging;
using ReconciliationService.Infrastructure.Persistence;
using ReconciliationService.Infrastructure.Runtime;
using StackExchange.Redis;

var builder = WebApplication.CreateBuilder(args);

var httpPort = Environment.GetEnvironmentVariable("HTTP_PORT")?.Trim();
if (!string.IsNullOrEmpty(httpPort))
{
    builder.WebHost.UseUrls($"http://0.0.0.0:{httpPort}");
}
else if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable("ASPNETCORE_URLS")))
{
    builder.WebHost.UseUrls("http://0.0.0.0:8088");
}

var pgConnStr = ConnectionStringHelper.NormalizePostgresConnectionString(
    Environment.GetEnvironmentVariable("DATABASE_URL")
    ?? builder.Configuration.GetConnectionString("Postgres"));

builder.Services.AddDbContext<ReconciliationDbContext>(options =>
    options.UseNpgsql(pgConnStr));

var redisAddr = Environment.GetEnvironmentVariable("REDIS_ADDR")?.Trim();
if (!string.IsNullOrEmpty(redisAddr))
{
    builder.Services.AddSingleton<IConnectionMultiplexer>(_ =>
        ConnectionMultiplexer.Connect($"{redisAddr},abortConnect=false,connectTimeout=1000"));
}
else
{
    builder.Services.AddSingleton<IConnectionMultiplexer>(_ => null!);
}

var kafkaOptions = new KafkaReconciliationOptions
{
    Enabled = !string.Equals(Environment.GetEnvironmentVariable("KAFKA_ENABLED"), "false", StringComparison.OrdinalIgnoreCase),
    BootstrapServers = Environment.GetEnvironmentVariable("KAFKA_BOOTSTRAP_SERVERS") ?? "localhost:9092",
    ConsumerGroupId = Environment.GetEnvironmentVariable("KAFKA_CONSUMER_GROUP") ?? "reconciliation-service-group"
};
builder.Services.AddSingleton(kafkaOptions);

var authSettings = new ReconAuthSettings(
    Environment.GetEnvironmentVariable("INTERNAL_API_KEY") ?? "senhong-internal-chatbot-key-2026",
    Environment.GetEnvironmentVariable("JWT_SECRET") ?? string.Empty,
    !string.Equals(Environment.GetEnvironmentVariable("RECON_AUTH_DISABLED"), "true", StringComparison.OrdinalIgnoreCase));
builder.Services.AddSingleton(authSettings);

builder.Services.AddScoped<IReconciliationRepository, EfReconciliationRepository>();
builder.Services.AddSingleton<IReconciliationEventPublisher, KafkaReconciliationEventPublisher>();
builder.Services.AddSingleton<IReconciliationLock, RedisReconciliationLock>();
builder.Services.AddScoped<ReconciliationAppService>();
builder.Services.AddHostedService<KafkaReconciliationConsumer>();

if (string.Equals(Environment.GetEnvironmentVariable("RECON_EOD_CRON_ENABLED"), "true", StringComparison.OrdinalIgnoreCase))
{
    var cron = Environment.GetEnvironmentVariable("RECON_EOD_CRON") ?? "0 0 23 * * ?";
    builder.Services.AddQuartz(q =>
    {
        var jobKey = new JobKey("EodReconciliationJob");
        q.AddJob<EodReconciliationJob>(opts => opts.WithIdentity(jobKey));
        q.AddTrigger(opts => opts.ForJob(jobKey).WithIdentity("EodReconciliationTrigger").WithCronSchedule(cron));
    });
    builder.Services.AddQuartzHostedService(opts => opts.WaitForJobsToComplete = true);
}

builder.Services.AddOpenTelemetry()
    .ConfigureResource(r => r.AddService("reconciliation-service"))
    .WithTracing(tracing => tracing
        .AddAspNetCoreInstrumentation()
        .AddHttpClientInstrumentation()
        .AddSource("ReconciliationService"));

builder.Services.ConfigureHttpJsonOptions(opts =>
{
    opts.SerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.CamelCase;
});

var app = builder.Build();

await InitializeDatabaseAsync(app.Services);

app.Use(async (ctx, next) =>
{
    var traceId = ctx.Request.Headers["X-Trace-Id"].ToString().Trim();
    if (string.IsNullOrEmpty(traceId))
    {
        traceId = Activity.Current?.TraceId.ToString() ?? Guid.NewGuid().ToString();
        ctx.Request.Headers["X-Trace-Id"] = traceId;
    }

    ctx.Response.Headers["X-Trace-Id"] = traceId;
    Activity.Current?.SetTag("trace_id", traceId);
    await next();
});

app.Use(async (ctx, next) =>
{
    try
    {
        await next();
    }
    catch (DomainValidationException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new GenericApiResponse(false, ex.Message, null, ex.Message, "VALIDATION_ERROR"));
    }
    catch (DomainConflictException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status409Conflict;
        await ctx.Response.WriteAsJsonAsync(new GenericApiResponse(false, ex.Message, null, ex.Message, "CONFLICT"));
    }
    catch (KeyNotFoundException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status404NotFound;
        await ctx.Response.WriteAsJsonAsync(new GenericApiResponse(false, ex.Message, null, ex.Message, "NOT_FOUND"));
    }
    catch (BadHttpRequestException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new GenericApiResponse(false, ex.Message, null, ex.Message, "BAD_REQUEST"));
    }
});

app.UseHttpMetrics();

app.MapGet("/healthz", () =>
    Results.Ok(new GenericApiResponse(true, "UP", new { status = "UP", service = "reconciliation-service" })));

app.MapGet("/readyz", async (ReconciliationDbContext db, CancellationToken ct) =>
{
    try
    {
        var canConnect = await db.Database.CanConnectAsync(ct);
        if (!canConnect)
        {
            return Results.Json(
                new GenericApiResponse(false, "Database not ready", null, "NOT_READY", "NOT_READY"),
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        return Results.Ok(new GenericApiResponse(true, "READY", new { status = "READY", database = "UP" }));
    }
    catch (Exception ex)
    {
        return Results.Json(
            new GenericApiResponse(false, ex.Message, null, ex.Message, "NOT_READY"),
            statusCode: StatusCodes.Status503ServiceUnavailable);
    }
});

app.MapMetrics("/metrics");

var reconGroup = app.MapGroup("/api/v1/reconciliation")
    .AddEndpointFilter(async (efiCtx, next) =>
    {
        var settings = efiCtx.HttpContext.RequestServices.GetRequiredService<ReconAuthSettings>();
        var (isAuth, isAuthorized, authCtx) = AdminAuthHelper.Evaluate(efiCtx.HttpContext.Request, settings);
        if (!isAuth)
        {
            return Results.Json(
                new GenericApiResponse(false, "Missing or invalid authentication", null, "UNAUTHORIZED", "UNAUTHORIZED"),
                statusCode: StatusCodes.Status401Unauthorized);
        }

        if (!isAuthorized)
        {
            return Results.Json(
                new GenericApiResponse(false, "Admin or Reconciliation Ops role required", null, "FORBIDDEN", "FORBIDDEN"),
                statusCode: StatusCodes.Status403Forbidden);
        }

        efiCtx.HttpContext.Items["AuthContext"] = authCtx;
        return await next(efiCtx);
    });

reconGroup.MapPost("/statements/import", async (HttpRequest req, ReconciliationAppService svc, CancellationToken ct) =>
{
    var authCtx = (AuthContext)req.HttpContext.Items["AuthContext"]!;
    var contentType = req.ContentType ?? string.Empty;

    if (contentType.Contains("text/csv", StringComparison.OrdinalIgnoreCase)
        || req.HasFormContentType)
    {
        var partnerCode = req.Query["partnerCode"].ToString();
        var businessDate = req.Query["businessDate"].ToString();
        string csvText;
        if (req.HasFormContentType)
        {
            var form = await req.ReadFormAsync(ct);
            if (string.IsNullOrEmpty(partnerCode))
            {
                partnerCode = form["partnerCode"].ToString();
            }

            if (string.IsNullOrEmpty(businessDate))
            {
                businessDate = form["businessDate"].ToString();
            }

            var file = form.Files.GetFile("file") ?? form.Files.FirstOrDefault()
                ?? throw new DomainValidationException("CSV file is required.");
            using var sr = new StreamReader(file.OpenReadStream());
            csvText = await sr.ReadToEndAsync(ct);
        }
        else
        {
            using var sr = new StreamReader(req.Body);
            csvText = await sr.ReadToEndAsync(ct);
        }

        var parsedItems = StatementCsvParser.ParseCsv(csvText);
        var csvRequest = new StatementImportRequest(
            partnerCode,
            businessDate,
            parsedItems.Select(p => new StatementRecordInput(
                p.ExternalRef, p.TransactionId, p.AmountVnd, p.Currency, p.Status, p.SettledAt)).ToList());
        var csvResult = await svc.ImportStatementAsync(csvRequest, authCtx.ActorId, "CSV", ct);
        return Results.Ok(new GenericApiResponse(true, "Imported partner CSV statement", csvResult));
    }

    var body = await req.ReadFromJsonAsync<StatementImportRequest>(ct)
        ?? throw new DomainValidationException("Request body is required.");
    var res = await svc.ImportStatementAsync(body, authCtx.ActorId, "JSON", ct);
    return Results.Ok(new GenericApiResponse(true, "Imported partner statement", res));
});

reconGroup.MapPost("/runs", async (
    HttpRequest req,
    TriggerReconciliationRunRequest body,
    ReconciliationAppService svc,
    CancellationToken ct) =>
{
    var authCtx = (AuthContext)req.HttpContext.Items["AuthContext"]!;
    var traceId = AdminAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var run = await svc.TriggerRunAsync(body, authCtx.ActorId, traceId, ct);
    return Results.Ok(new GenericApiResponse(true, "Reconciliation run completed", MapRun(run)));
});

reconGroup.MapGet("/runs", async (ReconciliationAppService svc, CancellationToken ct) =>
{
    var runs = await svc.ListRunsAsync(ct);
    return Results.Ok(new GenericApiResponse(true, "Reconciliation runs", runs.Select(MapRun).ToList()));
});

reconGroup.MapGet("/runs/{id}/report", async (
    string id,
    string? format,
    HttpRequest req,
    ReconciliationAppService svc,
    CancellationToken ct) =>
{
    var fmt = string.IsNullOrWhiteSpace(format) ? "json" : format.Trim().ToLowerInvariant();
    var (run, content, _) = await svc.GetRunReportAsync(id, fmt, ct);

    if (fmt == "csv" && req.Headers.Accept.ToString().Contains("text/csv", StringComparison.OrdinalIgnoreCase))
    {
        return Results.Text(content, "text/csv; charset=utf-8");
    }

    object? parsedReport = fmt == "json"
        ? JsonSerializer.Deserialize<JsonElement>(content)
        : content;

    return Results.Ok(new GenericApiResponse(true, "Deterministic EOD report", new
    {
        runId = run.RunId,
        businessDate = run.BusinessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        partnerCode = run.PartnerCode,
        dryRun = run.DryRun,
        format = fmt,
        reportSha256 = run.ReportSha256,
        report = parsedReport,
        rawContent = content
    }));
});

reconGroup.MapGet("/breaks", async (
    string? status,
    string? breakType,
    ReconciliationAppService svc,
    CancellationToken ct) =>
{
    var breaks = await svc.ListBreaksAsync(status, breakType, ct);
    return Results.Ok(new GenericApiResponse(true, "Reconciliation breaks", breaks.Select(MapBreak).ToList()));
});

reconGroup.MapPost("/breaks/{id}/resolve", async (
    string id,
    HttpRequest req,
    ResolveBreakRequest body,
    ReconciliationAppService svc,
    CancellationToken ct) =>
{
    var authCtx = (AuthContext)req.HttpContext.Items["AuthContext"]!;
    var updated = await svc.ResolveBreakAsync(id, body, authCtx.ActorId, ct);
    return Results.Ok(new GenericApiResponse(true, "Updated reconciliation break", MapBreak(updated)));
});

app.Run();

static object MapRun(ReconciliationRunEntity r) => new
{
    runId = r.RunId,
    businessDate = r.BusinessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
    partnerCode = r.PartnerCode,
    dryRun = r.DryRun,
    totalInternalCount = r.TotalInternalCount,
    totalExternalCount = r.TotalExternalCount,
    matchedCount = r.MatchedCount,
    breakCount = r.BreakCount,
    totalMatchedAmountVnd = r.TotalMatchedAmountVnd,
    reportSha256 = r.ReportSha256,
    executedBy = r.ExecutedBy,
    completedAt = r.CompletedAt.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture)
};

static object MapBreak(ReconciliationBreakEntity b) => new
{
    breakId = b.BreakId,
    runId = b.RunId,
    businessDate = b.BusinessDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
    partnerCode = b.PartnerCode,
    transactionId = b.TransactionId,
    externalRef = b.ExternalRef,
    breakType = b.BreakType.ToString(),
    severity = b.Severity.ToString(),
    internalAmountVnd = b.InternalAmountVnd,
    externalAmountVnd = b.ExternalAmountVnd,
    status = b.Status.ToString(),
    owner = b.Owner,
    slaDueAt = b.SlaDueAt.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
    resolutionNote = b.ResolutionNote,
    adjustmentDryRunPreview = b.AdjustmentDryRunPreview,
    resolvedBy = b.ResolvedBy,
    resolvedAt = b.ResolvedAt?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
    createdAt = b.CreatedAt.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture)
};

static async Task InitializeDatabaseAsync(IServiceProvider services)
{
    using var scope = services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<ReconciliationDbContext>();
    if (!db.Database.IsRelational())
    {
        await db.Database.EnsureCreatedAsync();
        return;
    }

    var deadline = DateTimeOffset.UtcNow.AddSeconds(30);
    while (true)
    {
        try
        {
            await db.Database.MigrateAsync();
            return;
        }
        catch when (DateTimeOffset.UtcNow < deadline)
        {
            await Task.Delay(1000);
        }
    }
}

public partial class Program;