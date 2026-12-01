namespace LendingService.Domain;

public class LendingValidationException(string message) : Exception(message);

public class LendingStateException(string message) : Exception(message);

public class LendingForbiddenException(string message) : Exception(message);

public class MakerCheckerViolationException(string message) : Exception(message);

public enum RepaymentMethod
{
    REDUCING_BALANCE,
    ANNUITY
}

public sealed record LoanProductDefinition(
    string ProductType,
    string ProductName,
    string Description,
    decimal MinAmount,
    decimal MaxAmount,
    decimal AnnualRate,
    IReadOnlyList<int> AvailableTerms);

public static class LoanProductCatalog
{
    private static readonly IReadOnlyList<LoanProductDefinition> Products =
    [
        new(
            "VAY_TIEU_DUNG_NHANH",
            "Vay Tiêu Dùng Sen Hồng",
            "Duyệt tự động 15 phút, giải ngân trực tiếp vào ví Sen Hồng",
            5_000_000m,
            50_000_000m,
            14.4m,
            [3, 6, 12, 24]),
        new(
            "VAY_THAU_CHI",
            "Vay Thấu Chi Tiêu Dùng",
            "Chi tiêu trước trả tiền sau, miễn lãi tối đa 45 ngày",
            5_000_000m,
            30_000_000m,
            13.5m,
            [3, 6, 12])
    ];

    public static IReadOnlyList<LoanProductDefinition> GetAll() => Products;

    public static LoanProductDefinition GetRequired(string productType)
    {
        var match = Products.FirstOrDefault(p =>
            string.Equals(p.ProductType, productType?.Trim(), StringComparison.OrdinalIgnoreCase));
        return match ?? throw new LendingValidationException($"Gói vay không hợp lệ: {productType}");
    }
}