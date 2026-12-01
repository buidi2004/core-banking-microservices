using System.Globalization;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.IdentityModel.Tokens;

namespace ReconciliationService.Api;

public sealed record GenericApiResponse(
    bool Success,
    string Message,
    object? Data = null,
    string? Error = null,
    string? ErrorCode = null);

public sealed record ReconAuthSettings(
    string InternalApiKey,
    string JwtSecret,
    bool RequireAuth);

public sealed record AuthContext(string ActorId, string Roles);

internal static class ConnectionStringHelper
{
    public static string NormalizePostgresConnectionString(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return "Host=localhost;Port=5439;Database=ewallet_reconciliation_db;Username=reconciliation_db_user;Password=ReconDb#Secure2026!;Include Error Detail=true";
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
        var database = slashIdx >= 0 ? hostPath[(slashIdx + 1)..] : "ewallet_reconciliation_db";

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

internal static class AdminAuthHelper
{
    public static (bool IsAuthenticated, bool IsAuthorized, AuthContext Context) Evaluate(
        HttpRequest req,
        ReconAuthSettings settings)
    {
        if (!settings.RequireAuth)
        {
            var actor = HeaderOrDefault(req, "X-User-Id", "ops-dev");
            var rolesHeader = ResolveRolesHeader(req);
            return (true, true, new AuthContext(actor, string.IsNullOrEmpty(rolesHeader) ? "ROLE_ADMIN" : rolesHeader));
        }

        var roles = ResolveRolesHeader(req);
        var actorId = HeaderOrDefault(req, "X-User-Id", "ops");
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
                    actorId = principal.FindFirstValue(ClaimTypes.NameIdentifier)
                        ?? principal.FindFirstValue(JwtRegisteredClaimNames.Sub)
                        ?? actorId;
                    if (string.IsNullOrWhiteSpace(roles))
                    {
                        var claimRoles = principal.Claims
                            .Where(c => c.Type is ClaimTypes.Role or "role" or "roles")
                            .Select(c => c.Value);
                        roles = string.Join(",", claimRoles);
                    }
                }
            }
        }

        if (!authenticated)
        {
            return (false, false, new AuthContext(actorId, roles));
        }

        var authorized = IsAdminOrOps(roles)
            || (HttpMethods.IsGet(req.Method) && IsTellerReadOnly(roles));
        return (true, authorized, new AuthContext(actorId, roles));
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

    private static bool IsAdminOrOps(string roles)
    {
        if (string.IsNullOrWhiteSpace(roles))
        {
            return false;
        }

        var upper = roles.ToUpperInvariant();
        return upper.Contains("ADMIN", StringComparison.Ordinal)
            || upper.Contains("MANAGER", StringComparison.Ordinal)
            || upper.Contains("OPS", StringComparison.Ordinal)
            || upper.Contains("RECONCILIATION", StringComparison.Ordinal);
    }

    private static bool IsTellerReadOnly(string roles)
        => !string.IsNullOrWhiteSpace(roles)
           && roles.ToUpperInvariant().Contains("TELLER", StringComparison.Ordinal);

    public static string HeaderOrDefault(HttpRequest req, string name, string fallback)
    {
        var value = req.Headers[name].ToString().Trim();
        return string.IsNullOrEmpty(value) ? fallback : value;
    }

    public static DateTimeOffset ParseDateOrNow(DateOnly businessDate)
        => new(businessDate.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc), TimeSpan.Zero);

    public static string FormatIso(DateTimeOffset dto)
        => dto.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture);
}