using System.Diagnostics;
using System.Text.Json;
using LendingService.Api;
using LendingService.Application;
using LendingService.Domain;
using LendingService.Infrastructure.Clients;
using LendingService.Infrastructure.Messaging;
using LendingService.Infrastructure.Persistence;
using LendingService.Infrastructure.Security;
using Microsoft.EntityFrameworkCore;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;
using Prometheus;
using Quartz;

var builder = WebApplication.CreateBuilder(args);

var httpPort = Environment.GetEnvironmentVariable("HTTP_PORT")?.Trim();
if (!string.IsNullOrEmpty(httpPort))
{
    builder.WebHost.UseUrls($"http://0.0.0.0:{httpPort}");
}
else if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable("ASPNETCORE_URLS")))
{
    builder.WebHost.UseUrls("http://0.0.0.0:8089");
}

var pgConnStr = ConnectionStringHelper.NormalizePostgresConnectionString(
    Environment.GetEnvironmentVariable("DATABASE_URL")
    ?? builder.Configuration.GetConnectionString("Postgres"));

builder.Services.AddDbContext<LendingDbContext>(options =>
    options.UseNpgsql(pgConnStr));

var internalApiKey = Environment.GetEnvironmentVariable("INTERNAL_API_KEY") ?? "senhong-internal-chatbot-key-2026";
var jwtSecret = Environment.GetEnvironmentVariable("JWT_SECRET");
if (string.IsNullOrWhiteSpace(jwtSecret))
{
    jwtSecret = Environment.GetEnvironmentVariable("WALLET_JWT_SECRET");
}
if (string.IsNullOrWhiteSpace(jwtSecret))
{
    jwtSecret = builder.Configuration["Jwt:Secret"] ?? string.Empty;
}

var authSettings = new LendingAuthSettings(
    internalApiKey,
    jwtSecret,
    !string.Equals(Environment.GetEnvironmentVariable("LENDING_AUTH_DISABLED"), "true", StringComparison.OrdinalIgnoreCase));
builder.Services.AddSingleton(authSettings);

var paymentOptions = new PaymentClientOptions
{
    BaseUrl = Environment.GetEnvironmentVariable("PAYMENT_SERVICE_URL") ?? "http://localhost:8083",
    InternalApiKey = internalApiKey
};
builder.Services.AddSingleton(paymentOptions);
builder.Services.AddHttpClient<IPaymentInternalClient, PaymentServiceHttpClient>(client =>
{
    client.BaseAddress = new Uri(paymentOptions.BaseUrl);
    client.Timeout = TimeSpan.FromSeconds(10);
});

var dualRunOptions = new DualRunOptions
{
    Enabled = string.Equals(Environment.GetEnvironmentVariable("LENDING_DUAL_RUN_ENABLED"), "true", StringComparison.OrdinalIgnoreCase),
    TimeoutMs = int.TryParse(Environment.GetEnvironmentVariable("LENDING_DUAL_RUN_TIMEOUT_MS"), out var drMs) ? drMs : 500
};
builder.Services.AddSingleton(dualRunOptions);
builder.Services.AddSingleton<IDualRunMetricsRecorder>(new PrometheusDualRunMetricsRecorder());
builder.Services.AddHttpClient<IDualRunScheduleComparer, PaymentDualRunScheduleComparer>(client =>
{
    client.BaseAddress = new Uri(paymentOptions.BaseUrl);
    client.Timeout = TimeSpan.FromSeconds(2);
});

var riskOptions = new RiskGrpcOptions
{
    Address = Environment.GetEnvironmentVariable("RISK_GRPC_ADDR") ?? "http://localhost:9191",
    Mode = Environment.GetEnvironmentVariable("RISK_MODE") ?? "shadow",
    TimeoutMs = int.TryParse(Environment.GetEnvironmentVariable("RISK_GRPC_TIMEOUT_MS"), out var ms) ? ms : 150
};
builder.Services.AddSingleton(riskOptions);
builder.Services.AddSingleton<IRiskAssessmentClient, RiskGrpcAssessmentClient>();

var tokenOptions = new TokenValidatorOptions
{
    JwtSecret = jwtSecret,
    AllowDemoTokens = string.Equals(Environment.GetEnvironmentVariable("LENDING_ALLOW_DEMO_TOKENS"), "true", StringComparison.OrdinalIgnoreCase)
};
builder.Services.AddSingleton(tokenOptions);
builder.Services.AddSingleton<IPinOtpTokenValidator, JwtPinOtpTokenValidator>();

var kafkaOptions = new KafkaLendingOptions
{
    Enabled = !string.Equals(Environment.GetEnvironmentVariable("KAFKA_ENABLED"), "false", StringComparison.OrdinalIgnoreCase),
    BootstrapServers = Environment.GetEnvironmentVariable("KAFKA_BOOTSTRAP_SERVERS") ?? "localhost:9092",
    ConsumerGroupId = Environment.GetEnvironmentVariable("KAFKA_CONSUMER_GROUP") ?? "lending-service-group"
};
builder.Services.AddSingleton(kafkaOptions);

builder.Services.AddScoped<ILoanRepository, EfLoanRepository>();
builder.Services.AddSingleton<ILoanEventPublisher, KafkaLoanEventPublisher>();
builder.Services.AddScoped<LendingAppService>();
builder.Services.AddHostedService<KafkaPaymentLifecycleConsumer>();

if (string.Equals(Environment.GetEnvironmentVariable("LENDING_DAILY_CRON_ENABLED"), "true", StringComparison.OrdinalIgnoreCase))
{
    var cron = Environment.GetEnvironmentVariable("LENDING_DAILY_CRON") ?? "0 5 0 * * ?";
    builder.Services.AddQuartz(q =>
    {
        var jobKey = new JobKey("DailyAccrualAndCicJob");
        q.AddJob<DailyAccrualAndCicJob>(opts => opts.WithIdentity(jobKey));
        q.AddTrigger(opts => opts.ForJob(jobKey).WithIdentity("DailyAccrualAndCicTrigger").WithCronSchedule(cron));
    });
    builder.Services.AddQuartzHostedService(opts => opts.WaitForJobsToComplete = true);
}

builder.Services.AddOpenTelemetry()
    .ConfigureResource(r => r.AddService("lending-service"))
    .WithTracing(tracing => tracing
        .AddAspNetCoreInstrumentation()
        .AddHttpClientInstrumentation()
        .AddSource("LendingService"));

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
    catch (MakerCheckerViolationException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status403Forbidden;
        await ctx.Response.WriteAsJsonAsync(new ApiResponse(false, ex.Message, null, "MAKER_CHECKER_VIOLATION", "MAKER_CHECKER_VIOLATION"));
    }
    catch (LendingForbiddenException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status403Forbidden;
        await ctx.Response.WriteAsJsonAsync(new ApiResponse(false, ex.Message, null, "FORBIDDEN", "FORBIDDEN"));
    }
    catch (LendingValidationException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new ApiResponse(false, ex.Message, null, "BAD_REQUEST", "BAD_REQUEST"));
    }
    catch (LendingStateException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new ApiResponse(false, ex.Message, null, "ILLEGAL_STATE", "ILLEGAL_STATE"));
    }
    catch (BadHttpRequestException ex)
    {
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new ApiResponse(false, "Dữ liệu yêu cầu không đúng định dạng JSON: " + ex.Message, null, "BAD_REQUEST", "BAD_REQUEST"));
    }
});

app.UseHttpMetrics();

app.MapGet("/healthz", () =>
    Results.Ok(new ApiResponse(true, "UP", new { status = "UP", service = "lending-service" })));

app.MapGet("/readyz", async (LendingDbContext db, CancellationToken ct) =>
{
    try
    {
        var canConnect = await db.Database.CanConnectAsync(ct);
        if (!canConnect)
        {
            return Results.Json(
                new ApiResponse(false, "Database not ready", null, "NOT_READY", "NOT_READY"),
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        return Results.Ok(new ApiResponse(true, "READY", new { status = "READY", database = "UP" }));
    }
    catch (Exception ex)
    {
        return Results.Json(
            new ApiResponse(false, ex.Message, null, ex.Message, "NOT_READY"),
            statusCode: StatusCodes.Status503ServiceUnavailable);
    }
});

app.MapMetrics("/metrics");

// Public endpoint (matching JwtAuthenticationFilter PUBLIC_PATH_PREFIXES)
app.MapGet("/api/v1/loans/products", (LendingAppService svc) =>
    Results.Ok(new ApiResponse(true, "Lấy danh sách gói vay thành công", svc.GetProducts())));

var loansGroup = app.MapGroup("/api/v1/loans")
    .AddEndpointFilter(async (efiCtx, next) =>
    {
        var settings = efiCtx.HttpContext.RequestServices.GetRequiredService<LendingAuthSettings>();
        var path = efiCtx.HttpContext.Request.Path.Value ?? string.Empty;
        var isStaffEndpoint = path.EndsWith("/approve", StringComparison.Ordinal)
            || path.EndsWith("/reject", StringComparison.Ordinal)
            || path.EndsWith("/pending", StringComparison.Ordinal)
            || path.Contains("/cic", StringComparison.Ordinal);

        var (isAuth, authCtx) = LendingAuthHelper.Evaluate(
            efiCtx.HttpContext.Request,
            settings,
            defaultUserId: isStaffEndpoint ? "teller1" : "user-me",
            defaultRoles: isStaffEndpoint ? "ROLE_TELLER" : string.Empty);

        if (!isAuth)
        {
            return Results.Json(
                new ApiResponse(false, "Missing or invalid authentication", null, "UNAUTHORIZED", "UNAUTHORIZED"),
                statusCode: StatusCodes.Status401Unauthorized);
        }

        efiCtx.HttpContext.Items["LendingAuth"] = authCtx;
        return await next(efiCtx);
    });

loansGroup.MapPost("/apply", async (
    HttpRequest req,
    LoanApplicationRequest body,
    LendingAppService svc,
    CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var resp = await svc.ApplyLoanAsync(auth.UserId, body, traceId, ct);
    return Results.Ok(new ApiResponse(true, "Hồ sơ vay đã được tiếp nhận thành công và đang chờ cán bộ ngân hàng phê duyệt", resp));
});

loansGroup.MapGet("/pending", async (HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var list = await svc.GetPendingLoansAsync(auth.Roles, ct);
    return Results.Ok(new ApiResponse(true, "Lấy danh sách hồ sơ vay chờ duyệt thành công", list));
});

loansGroup.MapPost("/{id}/approve", async (
    string id,
    HttpRequest req,
    LendingAppService svc,
    CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var idemKey = req.Headers["X-Idempotency-Key"].ToString().Trim();
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var resp = await svc.ApproveLoanAsync(
        id,
        auth.UserId,
        auth.Roles,
        string.IsNullOrEmpty(idemKey) ? null : idemKey,
        traceId,
        ct);
    return Results.Ok(new ApiResponse(true, "Phê duyệt và giải ngân khoản vay thành công", resp));
});

loansGroup.MapPost("/{id}/reject", async (
    string id,
    string? reason,
    HttpRequest req,
    LendingAppService svc,
    CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var resp = await svc.RejectLoanAsync(id, auth.UserId, auth.Roles, reason, ct);
    return Results.Ok(new ApiResponse(true, "Từ chối hồ sơ vay thành công", resp));
});

loansGroup.MapGet("", async (HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var list = await svc.GetUserLoansAsync(auth.UserId, ct);
    return Results.Ok(new ApiResponse(true, "Lấy danh sách khoản vay thành công", list));
});

loansGroup.MapGet("/{id}", async (string id, HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var ownerFilter = LendingAuthHelper.IsStaff(auth.Roles) ? null : auth.UserId;
    var detail = await svc.GetLoanDetailAsync(id, ownerFilter, ct);
    return Results.Ok(new ApiResponse(true, "Lấy chi tiết khoản vay thành công", detail));
});

loansGroup.MapGet("/{id}/schedule", async (string id, HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var ownerFilter = LendingAuthHelper.IsStaff(auth.Roles) ? null : auth.UserId;
    var schedule = await svc.GetLoanScheduleAsync(id, ownerFilter, ct);
    return Results.Ok(new ApiResponse(true, "Lấy lịch trả nợ thành công", schedule));
});

loansGroup.MapPost("/{id}/repay", async (
    string id,
    HttpRequest req,
    LoanRepaymentRequest body,
    LendingAppService svc,
    CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var idemKey = req.Headers["X-Idempotency-Key"].ToString().Trim();
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var resp = await svc.RepayTermAsync(
        id,
        auth.UserId,
        body,
        string.IsNullOrEmpty(idemKey) ? null : idemKey,
        traceId,
        ct);
    return Results.Ok(new ApiResponse(true, resp.Message, resp));
});

loansGroup.MapPost("/{id}/settle", async (
    string id,
    HttpRequest req,
    LendingAppService svc,
    CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var idemKey = req.Headers["X-Idempotency-Key"].ToString().Trim();
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    string? pinToken = null;
    if (req.ContentLength is > 0 || req.Headers.ContainsKey("Transfer-Encoding"))
    {
        using var doc = await JsonDocument.ParseAsync(req.Body, cancellationToken: ct);
        if (doc.RootElement.ValueKind == JsonValueKind.Object
            && doc.RootElement.TryGetProperty("pinToken", out var pt)
            && pt.ValueKind == JsonValueKind.String)
        {
            pinToken = pt.GetString();
        }
    }

    var resp = await svc.SettleLoanEarlyAsync(
        id,
        auth.UserId,
        pinToken,
        string.IsNullOrEmpty(idemKey) ? null : idemKey,
        traceId,
        ct);
    return Results.Ok(new ApiResponse(true, resp.Message, resp));
});

loansGroup.MapPost("/admin/cic-classify", async (HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var report = await svc.ClassifyCicDebtAsync(auth.Roles, traceId, ct);
    return Results.Ok(new ApiResponse(true, "Phân loại nợ 5 nhóm CIC & trích lập dự phòng thành công", report));
});

loansGroup.MapPost("/cic/classify", async (HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var report = await svc.ClassifyCicDebtAsync(auth.Roles, traceId, ct);
    return Results.Ok(new ApiResponse(true, "Phân loại nợ 5 nhóm CIC & trích lập dự phòng thành công", report));
});

loansGroup.MapGet("/admin/cic-report", async (HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var report = await svc.ClassifyCicDebtAsync(auth.Roles, traceId, ct);
    return Results.Ok(new ApiResponse(true, "Báo cáo phân loại nợ 5 nhóm CIC (Thông tư 11/2021/TT-NHNN)", report));
});

loansGroup.MapGet("/cic/report", async (HttpRequest req, LendingAppService svc, CancellationToken ct) =>
{
    var auth = (LendingAuthContext)req.HttpContext.Items["LendingAuth"]!;
    var traceId = LendingAuthHelper.HeaderOrDefault(req, "X-Trace-Id", Guid.NewGuid().ToString());
    var report = await svc.ClassifyCicDebtAsync(auth.Roles, traceId, ct);
    return Results.Ok(new ApiResponse(true, "Báo cáo phân loại nợ 5 nhóm CIC (Thông tư 11/2021/TT-NHNN)", report));
});

app.Run();

static async Task InitializeDatabaseAsync(IServiceProvider services)
{
    using var scope = services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<LendingDbContext>();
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