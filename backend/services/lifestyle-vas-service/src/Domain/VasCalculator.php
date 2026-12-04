<?php

declare(strict_types=1);

namespace App\Domain;

final class VasCalculator
{
    public const FLIGHT_INSURANCE_VND = 55000;
    public const FLIGHT_BAGGAGE_VND = 180000;
    public const BHYT_MONTHLY_VND = 81000;
    public const POVERTY_BENCHMARK_VND = 1500000;

    /**
     * Computes BHXH / BHYT contribution matching Mobile SocialInsuranceScreen.
     *
     * @return array{grossVnd:int, subsidyVnd:int, netAmountVnd:int, formula:string}
     */
    public static function calculateSocialInsurance(
        int $serviceType,
        int $monthlyIncomeVnd,
        int $durationMonths,
        int $subsidyPercent
    ): array {
        if (!in_array($durationMonths, [1, 3, 6, 12], true)) {
            throw new \InvalidArgumentException('Kỳ hạn đóng BHXH/BHYT phải là 1, 3, 6 hoặc 12 tháng');
        }
        if ($serviceType === 1) {
            $total = self::BHYT_MONTHLY_VND * $durationMonths;
            return [
                'grossVnd' => $total,
                'subsidyVnd' => 0,
                'netAmountVnd' => $total,
                'formula' => 'BHYT hộ gia đình: 81.000đ x số tháng',
            ];
        }
        if ($monthlyIncomeVnd < 1500000 || $monthlyIncomeVnd > 46800000) {
            throw new \InvalidArgumentException('Mức thu nhập đóng BHXH phải trong khoảng 1.500.000 - 46.800.000 VND');
        }
        if (!in_array($subsidyPercent, [10, 25, 30], true)) {
            throw new \InvalidArgumentException('Mức hỗ trợ nhà nước phải là 10%, 25% hoặc 30%');
        }

        $gross = (int) round(($monthlyIncomeVnd * 0.22) * $durationMonths);
        $subsidy = (int) round((self::POVERTY_BENCHMARK_VND * 0.22 * ($subsidyPercent / 100.0)) * $durationMonths);
        $net = max(0, $gross - $subsidy);

        return [
            'grossVnd' => $gross,
            'subsidyVnd' => $subsidy,
            'netAmountVnd' => $net,
            'formula' => 'BHXH tự nguyện: 22% thu nhập * tháng - trợ cấp chuẩn nghèo',
        ];
    }

    /**
     * @return array{baseVnd:int, insuranceVnd:int, baggageVnd:int, totalVnd:int}
     */
    public static function calculateFlightPrice(
        int $basePriceVnd,
        bool $addInsurance,
        bool $addExtraBaggage
    ): array {
        if ($basePriceVnd <= 0) {
            throw new \InvalidArgumentException('Giá vé cơ bản phải lớn hơn 0');
        }
        $ins = $addInsurance ? self::FLIGHT_INSURANCE_VND : 0;
        $bag = $addExtraBaggage ? self::FLIGHT_BAGGAGE_VND : 0;
        return [
            'baseVnd' => $basePriceVnd,
            'insuranceVnd' => $ins,
            'baggageVnd' => $bag,
            'totalVnd' => $basePriceVnd + $ins + $bag,
        ];
    }

    public static function calculateCommission(int $amountVnd, int $commissionBps): int
    {
        if ($amountVnd <= 0 || $commissionBps <= 0) {
            return 0;
        }
        return intdiv($amountVnd * $commissionBps, 10000);
    }

    public static function verifyWebhookHmac(string $rawBody, string $signatureHeader, string $secret): bool
    {
        $sig = trim($signatureHeader);
        if ($sig === '' || $secret === '') {
            return false;
        }
        if (str_starts_with(strtolower($sig), 'sha256=')) {
            $sig = substr($sig, 7);
        }
        $expected = hash_hmac('sha256', $rawBody, $secret);
        return hash_equals($expected, strtolower($sig));
    }
}
