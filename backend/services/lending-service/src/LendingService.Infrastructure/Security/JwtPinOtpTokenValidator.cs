using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using LendingService.Application;
using LendingService.Domain;

namespace LendingService.Infrastructure.Security;

public sealed class TokenValidatorOptions
{
    public string JwtSecret { get; set; } = string.Empty;
    public bool AllowDemoTokens { get; set; }
}

public sealed class JwtPinOtpTokenValidator(TokenValidatorOptions options) : IPinOtpTokenValidator
{
    public void ValidatePin(string userId, string pinToken)
    {
        if (options.AllowDemoTokens && pinToken == "pin-ok")
        {
            return;
        }

        if (!TryVerifyTokenClaims(pinToken, out var claims))
        {
            throw new LendingValidationException("Mã PIN không hợp lệ hoặc đã hết hạn xác thực");
        }

        var type = GetStr(claims, "type");
        var scope = GetStr(claims, "scope");
        var sub = GetStr(claims, "sub");
        if ((type != "PIN_TOKEN" && type != "BIOMETRIC_TOKEN")
            || scope != "TRANSACTION_AUTH"
            || !string.Equals(sub, userId, StringComparison.Ordinal))
        {
            throw new LendingValidationException("Mã PIN không hợp lệ hoặc đã hết hạn xác thực");
        }
    }

    public void ValidateOtp(string otpToken, string expectedPurpose)
    {
        if (options.AllowDemoTokens && otpToken == "otp-ok")
        {
            return;
        }

        if (!TryVerifyTokenClaims(otpToken, out var claims))
        {
            throw new LendingValidationException("Mã xác thực OTP không hợp lệ hoặc đã hết hạn");
        }

        var type = GetStr(claims, "type");
        var purpose = GetStr(claims, "purpose");
        var purposeMatch = string.IsNullOrEmpty(expectedPurpose)
            || string.Equals(purpose, expectedPurpose, StringComparison.OrdinalIgnoreCase)
            || string.Equals(purpose, "LOAN", StringComparison.OrdinalIgnoreCase)
            || string.Equals(purpose, "LOAN_APPLY", StringComparison.OrdinalIgnoreCase);

        if (type != "OTP_TOKEN" || !purposeMatch)
        {
            throw new LendingValidationException("Mã xác thực OTP không hợp lệ hoặc đã hết hạn");
        }
    }

    private bool TryVerifyTokenClaims(string token, out JsonElement payload)
    {
        payload = default;
        if (string.IsNullOrWhiteSpace(token) || string.IsNullOrWhiteSpace(options.JwtSecret))
        {
            return false;
        }

        var parts = token.Split('.');
        if (parts.Length != 3)
        {
            return false;
        }

        try
        {
            using var headerDoc = JsonDocument.Parse(Base64UrlDecode(parts[0]));
            var alg = GetStr(headerDoc.RootElement, "alg");
            var signingInput = Encoding.UTF8.GetBytes($"{parts[0]}.{parts[1]}");
            var keyBytes = Encoding.UTF8.GetBytes(options.JwtSecret);
            var expectedSig = ComputeHmac(alg, keyBytes, signingInput);
            if (expectedSig.Length == 0)
            {
                return false;
            }

            var actualSig = Base64UrlDecode(parts[2]);
            if (expectedSig.Length != actualSig.Length || !CryptographicOperations.FixedTimeEquals(expectedSig, actualSig))
            {
                return false;
            }

            using var doc = JsonDocument.Parse(Base64UrlDecode(parts[1]));
            if (doc.RootElement.ValueKind != JsonValueKind.Object)
            {
                return false;
            }

            var root = doc.RootElement.Clone();
            var now = DateTimeOffset.UtcNow;
            if (!IsNumericClaimPresentAndValid(root, "exp", exp => exp > now))
            {
                return false;
            }

            if (!IsNumericClaimPresentAndValid(root, "nbf", nbf => nbf <= now))
            {
                return false;
            }

            payload = root;
            return true;
        }
        catch
        {
            return false;
        }
    }

    private static byte[] ComputeHmac(string? alg, byte[] keyBytes, byte[] signingInput) => alg switch
    {
        "HS256" => HMACSHA256.HashData(keyBytes, signingInput),
        "HS384" => HMACSHA384.HashData(keyBytes, signingInput),
        "HS512" => HMACSHA512.HashData(keyBytes, signingInput),
        _ => []
    };

    private static bool IsNumericClaimPresentAndValid(JsonElement root, string name, Func<DateTimeOffset, bool> predicate)
    {
        if (!root.TryGetProperty(name, out var el))
        {
            return true;
        }

        if (el.ValueKind != JsonValueKind.Number)
        {
            return false;
        }

        long seconds;
        if (el.TryGetInt64(out var intVal))
        {
            seconds = intVal;
        }
        else if (el.TryGetDecimal(out var decVal))
        {
            seconds = (long)decimal.Truncate(decVal);
        }
        else
        {
            return false;
        }

        return predicate(DateTimeOffset.FromUnixTimeSeconds(seconds));
    }

    private static string? GetStr(JsonElement el, string name)
        => el.ValueKind == JsonValueKind.Object
            && el.TryGetProperty(name, out var v)
            && v.ValueKind == JsonValueKind.String
            ? v.GetString()
            : null;

    private static byte[] Base64UrlDecode(string input)
    {
        var padded = input.Replace('-', '+').Replace('_', '/');
        switch (padded.Length % 4)
        {
            case 2: padded += "=="; break;
            case 3: padded += "="; break;
        }

        return Convert.FromBase64String(padded);
    }
}