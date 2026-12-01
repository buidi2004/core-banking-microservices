using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using FluentAssertions;
using LendingService.Domain;
using LendingService.Infrastructure.Security;

namespace LendingService.UnitTests;

public class JwtPinOtpTokenValidatorTests
{
    private const string Secret64Bytes = "70486a146a81fb73633b9ab5cd5a9852b8ec865ee4456006f95db874df6a86ae";

    [Theory]
    [InlineData("HS256")]
    [InlineData("HS384")]
    [InlineData("HS512")]
    public void ValidatePin_AcceptsValidPinTokenAcrossAllSupportedHmacAlgorithms(string alg)
    {
        var sut = CreateValidator();
        var token = SignToken(
            Secret64Bytes,
            alg,
            new
            {
                jti = Guid.NewGuid().ToString(),
                sub = "user-123",
                type = "PIN_TOKEN",
                scope = "TRANSACTION_AUTH",
                iat = DateTimeOffset.UtcNow.ToUnixTimeSeconds(),
                exp = DateTimeOffset.UtcNow.AddMinutes(5).ToUnixTimeSeconds()
            });

        var act = () => sut.ValidatePin("user-123", token);

        act.Should().NotThrow();
    }

    [Fact]
    public void ValidatePin_AcceptsBiometricTokenSignedWithHs512()
    {
        var sut = CreateValidator();
        var token = SignToken(
            Secret64Bytes,
            "HS512",
            new
            {
                sub = "user-123",
                type = "BIOMETRIC_TOKEN",
                scope = "TRANSACTION_AUTH",
                exp = DateTimeOffset.UtcNow.AddMinutes(2).ToUnixTimeSeconds()
            });

        var act = () => sut.ValidatePin("user-123", token);

        act.Should().NotThrow();
    }

    [Theory]
    [InlineData("HS256")]
    [InlineData("HS384")]
    [InlineData("HS512")]
    public void ValidateOtp_AcceptsValidOtpTokenAcrossAllSupportedHmacAlgorithms(string alg)
    {
        var sut = CreateValidator();
        var token = SignToken(
            Secret64Bytes,
            alg,
            new
            {
                sub = "0901234567",
                type = "OTP_TOKEN",
                purpose = "LOAN_APPLY",
                exp = DateTimeOffset.UtcNow.AddMinutes(10).ToUnixTimeSeconds()
            });

        var act = () => sut.ValidateOtp(token, "LOAN_APPLY");

        act.Should().NotThrow();
    }

    [Theory]
    [InlineData("none")]
    [InlineData("RS256")]
    [InlineData("")]
    public void ValidatePin_RejectsUnsupportedAlgorithm(string alg)
    {
        var sut = CreateValidator();
        var header = B64Url(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new { alg, typ = "JWT" })));
        var payload = B64Url(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
        {
            sub = "user-123",
            type = "PIN_TOKEN",
            scope = "TRANSACTION_AUTH",
            exp = DateTimeOffset.UtcNow.AddMinutes(5).ToUnixTimeSeconds()
        })));
        var token = $"{header}.{payload}.";

        var act = () => sut.ValidatePin("user-123", token);

        act.Should().Throw<LendingValidationException>();
    }

    [Fact]
    public void ValidatePin_RejectsExpiredOrMalformedExpToken()
    {
        var sut = CreateValidator();
        var expiredToken = SignToken(
            Secret64Bytes,
            "HS512",
            new
            {
                sub = "user-123",
                type = "PIN_TOKEN",
                scope = "TRANSACTION_AUTH",
                exp = DateTimeOffset.UtcNow.AddSeconds(-5).ToUnixTimeSeconds()
            });
        var malformedExpToken = SignToken(
            Secret64Bytes,
            "HS512",
            new
            {
                sub = "user-123",
                type = "PIN_TOKEN",
                scope = "TRANSACTION_AUTH",
                exp = "not-a-number"
            });

        var expiredAct = () => sut.ValidatePin("user-123", expiredToken);
        var malformedAct = () => sut.ValidatePin("user-123", malformedExpToken);

        expiredAct.Should().Throw<LendingValidationException>();
        malformedAct.Should().Throw<LendingValidationException>();
    }

    [Fact]
    public void ValidatePin_RejectsMismatchedUserIdOrWrongSignature()
    {
        var sut = CreateValidator();
        var wrongUserToken = SignToken(
            Secret64Bytes,
            "HS512",
            new
            {
                sub = "other-user",
                type = "PIN_TOKEN",
                scope = "TRANSACTION_AUTH",
                exp = DateTimeOffset.UtcNow.AddMinutes(5).ToUnixTimeSeconds()
            });
        var wrongSecretToken = SignToken(
            "different-secret-that-does-not-match-the-configured-secret-key-1234",
            "HS512",
            new
            {
                sub = "user-123",
                type = "PIN_TOKEN",
                scope = "TRANSACTION_AUTH",
                exp = DateTimeOffset.UtcNow.AddMinutes(5).ToUnixTimeSeconds()
            });

        var wrongUserAct = () => sut.ValidatePin("user-123", wrongUserToken);
        var wrongSecretAct = () => sut.ValidatePin("user-123", wrongSecretToken);

        wrongUserAct.Should().Throw<LendingValidationException>();
        wrongSecretAct.Should().Throw<LendingValidationException>();
    }

    private static JwtPinOtpTokenValidator CreateValidator()
        => new(new TokenValidatorOptions
        {
            JwtSecret = Secret64Bytes,
            AllowDemoTokens = false
        });

    private static string SignToken(string secret, string alg, object payloadObj)
    {
        var header = B64Url(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new { alg, typ = "JWT" })));
        var payload = B64Url(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(payloadObj)));
        var sigInput = Encoding.UTF8.GetBytes($"{header}.{payload}");
        var keyBytes = Encoding.UTF8.GetBytes(secret);
        var sigBytes = alg switch
        {
            "HS256" => HMACSHA256.HashData(keyBytes, sigInput),
            "HS384" => HMACSHA384.HashData(keyBytes, sigInput),
            "HS512" => HMACSHA512.HashData(keyBytes, sigInput),
            _ => throw new ArgumentOutOfRangeException(nameof(alg))
        };
        return $"{header}.{payload}.{B64Url(sigBytes)}";
    }

    private static string B64Url(byte[] bytes)
        => Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');
}
