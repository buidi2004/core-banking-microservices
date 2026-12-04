using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using LendingService.Application;
using Microsoft.IdentityModel.Tokens;
using Prometheus;

namespace LendingService.Api;

public sealed record ApiResponse(
    bool Success,
    string Message,
    object? Data = null,
    string? Error = null,
    string? ErrorCode = null);

public sealed record LendingAuthSettings(
    string InternalApiKey,
    string JwtSecret,
    bool RequireAuth);

public sealed record LendingAuthContext(string UserId, string Roles);

internal static class ConnectionStringHelper
{
    public static string NormalizePostgresConnectionString(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return "Host=localhost;Port=5439;Database=ewallet_lending_db;Username=lending_db_user;Password=LendingDb#Secure2026!;Include Error Detail=true";
        }

        var trimmed = raw.Trim();
        if (!trimmed.StartsWith("postgres://", StringComparison.OrdinalIgnoreCase)
            && !trimmed.StartsWith("postgresql://", StringComparison.OrdinalIgnoreCase))
        {
            return trimmed;
        }

        var schemeEnd = trimmed.IndexOf("://", StringComparison.Ordinal);
        var rest = trimmed[(schemeEnd + 3)..];
        var queryIdx = rest.IndexOf('?');
        if (queryIdx >= 0)
        {
            rest = rest[..queryIdx];
        }

        var atIdx = rest.LastIndexOf('@');
        var creds = atIdx >= 0 ? rest[..atIdx] : string.Empty;
        var hostPath = atIdx >= 0 ? rest[(atIdx + 1)..] : rest;

        var colonCredIdx = creds.IndexOf(':');
        var username = colonCredIdx >= 0 ? Uri.UnescapeDataString(creds[..colonCredIdx]) : Uri.UnescapeDataString(creds);
        var password = colonCredIdx >= 0 ? Uri.UnescapeDataString(creds[(colonCredIdx + 1)..]) : string.Empty;

        var slashIdx = hostPath.IndexOf('/');
        var hostPort = slashIdx >= 0 ? hostPath[..slashIdx] : hostPath;
        var database = slashIdx >= 0 ? hostPath[(slashIdx + 1)..] : "ewallet_lending_db";

        var portIdx = hostPort.LastIndexOf(':');
        var host = portIdx >= 0 ? hostPort[..portIdx] : hostPort;
        var port = portIdx >= 0 && int.TryParse(hostPort[(portIdx + 1)..], out var parsedPort) ? parsedPort : 5432;
        return new Npgsql.NpgsqlConnectionStringBuilder
        {
            Host = host,
            Port = port,
            Database = database,
            Username = username,
            Password = password,
            IncludeErrorDetail = true
        }.ConnectionString;
    }
}

internal static class LendingAuthHelper
{
    public static (bool IsAuthenticated, LendingAuthContext Context) Evaluate(
        HttpRequest req,
        LendingAuthSettings settings,
        string defaultUserId = "user-me",
        string defaultRoles = "")
    {
        var userId = HeaderOrDefault(req, "X-User-Id", defaultUserId);
        var roles = ResolveRolesHeader(req);
        if (string.IsNullOrWhiteSpace(roles))
        {
            roles = defaultRoles;
        }

        if (!settings.RequireAuth)
        {
            return (true, new LendingAuthContext(userId, roles));
        }

        var authenticated = false;
        var providedKey = req.Headers["X-Internal-Key"].ToString();
        if (!string.IsNullOrEmpty(settings.InternalApiKey) && !string.IsNullOrEmpty(providedKey))
        {
            var expectedBytes = Encoding.UTF8.GetBytes(settings.InternalApiKey);
            var providedBytes = Encoding.UTF8.GetBytes(providedKey);
            if (expectedBytes.Length == providedBytes.Length
                && CryptographicOperations.FixedTimeEquals(expectedBytes, providedBytes))
            {
                authenticated = true;
            }
        }

        if (!authenticated && !string.IsNullOrEmpty(settings.JwtSecret))
        {
            var authHeader = req.Headers.Authorization.ToString();
            if (authHeader.StartsWith("Bearer ", StringComparison.Ordinal))
            {
                var token = authHeader["Bearer ".Length..].Trim();
                if (TryValidateJwt(token, settings.JwtSecret, out var principal))
                {
                    authenticated = true;
                    if (string.IsNullOrWhiteSpace(req.Headers["X-User-Id"].ToString()))
                    {
                        userId = principal.FindFirstValue(ClaimTypes.NameIdentifier)
                            ?? principal.FindFirstValue(JwtRegisteredClaimNames.Sub)
                            ?? userId;
                    }

                    if (string.IsNullOrWhiteSpace(ResolveRolesHeader(req)))
                    {
                        var claimRoles = principal.Claims
                            .Where(c => c.Type is ClaimTypes.Role or "role" or "roles")
                            .Select(c => c.Value)
                            .ToList();
                        if (claimRoles.Count > 0)
                        {
                            roles = string.Join(",", claimRoles);
                        }
                    }
                }
            }
        }

        return (authenticated, new LendingAuthContext(userId, roles));
    }

    private static bool TryValidateJwt(string token, string secret, out ClaimsPrincipal principal)
    {
        principal = new ClaimsPrincipal();
        try
        {
            var handler = new JwtSecurityTokenHandler();
            var parameters = new TokenValidationParameters
            {
                ValidateIssuer = false,
                ValidateAudience = false,
                ValidateLifetime = true,
                ValidateIssuerSigningKey = true,
                IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secret)),
                ClockSkew = TimeSpan.FromSeconds(30)
            };
            principal = handler.ValidateToken(token, parameters, out _);
            return true;
        }
        catch
        {
            return false;
        }
    }

    private static string ResolveRolesHeader(HttpRequest req)
    {
        var roles = req.Headers["X-User-Roles"].ToString().Trim();
        if (string.IsNullOrEmpty(roles))
        {
            roles = req.Headers["X-User-Role"].ToString().Trim();
        }

        return roles;
    }

    public static string HeaderOrDefault(HttpRequest req, string name, string fallback)
    {
        var value = req.Headers[name].ToString().Trim();
        return string.IsNullOrEmpty(value) ? fallback : value;
    }

    public static bool IsStaff(string? roles)
    {
        if (string.IsNullOrWhiteSpace(roles)) return false;
        var upper = roles.ToUpperInvariant();
        return upper.Contains("TELLER", StringComparison.Ordinal)
            || upper.Contains("MANAGER", StringComparison.Ordinal)
            || upper.Contains("ADMIN", StringComparison.Ordinal)
            || upper.Contains("AUDITOR", StringComparison.Ordinal)
            || upper.Contains("STAFF", StringComparison.Ordinal);
    }
}

internal sealed class PrometheusDualRunMetricsRecorder : IDualRunMetricsRecorder
{
    private static readonly Counter DualRunComparisons = Metrics.CreateCounter(
        "lending_dual_run_comparisons_total",
        "Total dual-run schedule comparisons between Java payment-service and C# lending-service",
        new CounterConfiguration { LabelNames = ["result", "product_type"] });

    public void RecordScheduleComparison(string result, string productType)
        => DualRunComparisons.WithLabels(result, productType).Inc();
}