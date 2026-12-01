using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Quartz;
using ReconciliationService.Application;
using StackExchange.Redis;

namespace ReconciliationService.Infrastructure.Runtime;

public sealed class RedisReconciliationLock(
    IConnectionMultiplexer? redis,
    ILogger<RedisReconciliationLock> logger) : IReconciliationLock
{
    public async Task<IAsyncDisposable?> TryAcquireAsync(string key, TimeSpan ttl, CancellationToken ct = default)
    {
        if (redis is null || !redis.IsConnected)
        {
            return null;
        }

        try
        {
            var db = redis.GetDatabase();
            var token = Guid.NewGuid().ToString("N");
            var acquired = await db.StringSetAsync(key, token, ttl, When.NotExists);
            return acquired ? new ReleaseHandle(db, key, token) : null;
        }
        catch (Exception ex)
        {
            logger.LogWarning(ex, "Redis lock fallback for key={Key}", key);
            return null;
        }
    }

    private sealed class ReleaseHandle(IDatabase db, string key, string token) : IAsyncDisposable
    {
        private const string Lua = "if redis.call('get', KEYS[1]) == ARGV[1] then return redis.call('del', KEYS[1]) else return 0 end";

        public async ValueTask DisposeAsync()
        {
            try
            {
                await db.ScriptEvaluateAsync(Lua, [key], [token]);
            }
            catch
            {
                // Best-effort lock release
            }
        }
    }
}

[DisallowConcurrentExecution]
public sealed class EodReconciliationJob(
    IServiceScopeFactory scopeFactory,
    ILogger<EodReconciliationJob> logger) : IJob
{
    public async Task Execute(IJobExecutionContext context)
    {
        var today = DateOnly.FromDateTime(DateTime.UtcNow).ToString("yyyy-MM-dd");
        using var scope = scopeFactory.CreateScope();
        var svc = scope.ServiceProvider.GetRequiredService<ReconciliationAppService>();
        foreach (var partner in new[] { "NAPAS_MOCK", "VIETQR_MOCK" })
        {
            try
            {
                await svc.TriggerRunAsync(
                    new TriggerReconciliationRunRequest(partner, today, DryRun: false),
                    "quartz-eod",
                    $"eod-{today}-{partner}",
                    context.CancellationToken);
            }
            catch (Exception ex)
            {
                logger.LogWarning(ex, "Scheduled EOD reconciliation skipped/failed for {Partner} {Date}", partner, today);
            }
        }
    }
}