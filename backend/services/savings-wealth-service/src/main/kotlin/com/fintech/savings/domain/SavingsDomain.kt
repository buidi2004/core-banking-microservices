package com.fintech.savings.domain

import java.math.BigDecimal
import java.math.RoundingMode
import java.time.Instant
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.UUID

data class TermRateDto(
    val months: Int,
    val rate: BigDecimal,
    val tag: String
)

data class SavingsProductDto(
    val productType: String,
    val productName: String,
    val description: String,
    val badge: String,
    val minDeposit: BigDecimal,
    val baseRate: BigDecimal,
    val terms: List<TermRateDto>
)

data class SavingsAccountEntity(
    val id: UUID = UUID.randomUUID(),
    val userId: String,
    val walletId: String,
    val accountNumber: String,
    val productType: String,
    val productName: String,
    var principal: BigDecimal,
    val interestRate: BigDecimal,
    val termMonths: Int,
    var expectedInterest: BigDecimal,
    var accruedInterest: BigDecimal = BigDecimal.ZERO,
    val rolloverType: String = "AUTO_ROLLOVER_ALL",
    var status: String = "ACTIVE",
    val startDate: LocalDate,
    val maturityDate: LocalDate,
    var settledDate: Instant? = null,
    var settledAmount: BigDecimal? = null,
    val idempotencyKey: String? = null,
    val createdAt: Instant = Instant.now(),
    var updatedAt: Instant = Instant.now()
)

data class OpenSavingsCommand(
    val userId: String,
    val walletId: String?,
    val productType: String,
    val termMonths: Int,
    val depositAmount: BigDecimal,
    val rolloverType: String? = "AUTO_ROLLOVER_ALL",
    val pinToken: String? = null,
    val idempotencyKey: String? = null
)

data class SettleSavingsCommand(
    val accountIdOrNumber: String,
    val userId: String,
    val pinToken: String? = null,
    val idempotencyKey: String? = null
)

data class PartialWithdrawCommand(
    val accountIdOrNumber: String,
    val userId: String,
    val withdrawAmount: BigDecimal,
    val pinToken: String? = null,
    val idempotencyKey: String? = null,
    val adminOverride: Boolean = false
)

data class SavingsAccountResponse(
    val id: String,
    val userId: String,
    val walletId: String,
    val accountNumber: String,
    val productType: String,
    val productName: String,
    val principal: BigDecimal,
    val interestRate: BigDecimal,
    val termMonths: Int,
    val expectedInterest: BigDecimal,
    val accruedInterest: BigDecimal,
    val rolloverType: String,
    val status: String,
    val startDate: LocalDate,
    val maturityDate: LocalDate
)

data class SettleSavingsResponse(
    val accountNumber: String,
    val earlySettlement: Boolean,
    val principalReturned: BigDecimal,
    val interestEarned: BigDecimal,
    val totalPayout: BigDecimal,
    val creditedToWallet: String,
    val message: String
)

data class SettlementCalculation(
    val earlySettlement: Boolean,
    val interestEarned: BigDecimal,
    val totalPayout: BigDecimal
)

data class PartialWithdrawCalculation(
    val remainingPrincipal: BigDecimal,
    val withdrawnInterest: BigDecimal,
    val totalPayout: BigDecimal,
    val newExpectedInterest: BigDecimal
)

interface SavingsRepositoryPort {
    fun save(entity: SavingsAccountEntity): SavingsAccountEntity
    fun findByUserIdOrderByCreatedAtDesc(userId: String): List<SavingsAccountEntity>
    fun findAll(): List<SavingsAccountEntity>
    fun findByStatus(status: String): List<SavingsAccountEntity>
    fun findByIdempotencyKey(idempotencyKey: String): SavingsAccountEntity?
    fun findByIdOrAccountNumberAndUserId(idOrAccountNumber: String, userId: String): SavingsAccountEntity?
    fun findByIdOrAccountNumber(idOrAccountNumber: String): SavingsAccountEntity? =
        findAll().firstOrNull {
            val clean = idOrAccountNumber.trim()
            it.id.toString() == clean || it.accountNumber == clean
        }
}

object SavingsCalculator {
    private val NON_TERM_RATE = BigDecimal("0.2")
    private val MIN_REMAINING_PRINCIPAL = BigDecimal("500000")
    private val HUNDRED = BigDecimal.valueOf(100)
    private val TWELVE = BigDecimal.valueOf(12)
    private val DAYS_IN_YEAR = BigDecimal.valueOf(365)

    val STANDARD_TERMS: List<TermRateDto> = listOf(
        TermRateDto(1, BigDecimal("3.6"), ""),
        TermRateDto(3, BigDecimal("4.3"), ""),
        TermRateDto(6, BigDecimal("5.8"), "+0.3% online"),
        TermRateDto(12, BigDecimal("7.2"), "Ưu đãi hot"),
        TermRateDto(18, BigDecimal("7.3"), ""),
        TermRateDto(24, BigDecimal("7.4"), "Dài hạn")
    )

    fun products(): List<SavingsProductDto> = listOf(
        SavingsProductDto(
            productType = "TIET_KIEM_PHAT_LOC",
            productName = "Tiết Kiệm Phát Lộc",
            description = "Nhận toàn bộ lãi cuối kỳ với lãi suất sinh lời cao nhất",
            badge = "Lãi suất cao nhất",
            minDeposit = BigDecimal("1000000"),
            baseRate = BigDecimal("7.2"),
            terms = STANDARD_TERMS
        ),
        SavingsProductDto(
            productType = "TIET_KIEM_TRA_LAI_THANG",
            productName = "Tiết Kiệm Trả Lãi Tháng",
            description = "Nhận tiền lãi đều đặn vào ngày 01 hàng tháng để chi tiêu",
            badge = "Linh hoạt dòng tiền",
            minDeposit = BigDecimal("5000000"),
            baseRate = BigDecimal("6.5"),
            terms = STANDARD_TERMS
        ),
        SavingsProductDto(
            productType = "TICH_LUY_GUI_GOP",
            productName = "Tích Lũy Gửi Góp V-Plus",
            description = "Gửi thêm bất kỳ lúc nào từ 100.000đ, tích lũy tự động",
            badge = "Tích lũy linh hoạt",
            minDeposit = BigDecimal("500000"),
            baseRate = BigDecimal("6.0"),
            terms = STANDARD_TERMS
        )
    )

    fun minDepositFor(productType: String): BigDecimal = when (productType) {
        "TIET_KIEM_TRA_LAI_THANG" -> BigDecimal("5000000")
        "TICH_LUY_GUI_GOP" -> BigDecimal("500000")
        else -> BigDecimal("1000000")
    }

    fun rateForMonths(months: Int): BigDecimal =
        STANDARD_TERMS.firstOrNull { it.months == months }?.rate ?: BigDecimal("6.0")

    fun productNameFor(productType: String): String = when (productType) {
        "TIET_KIEM_TRA_LAI_THANG" -> "Tiết Kiệm Trả Lãi Tháng"
        "TICH_LUY_GUI_GOP" -> "Tích Lũy Gửi Góp V-Plus"
        else -> "Tiết Kiệm Phát Lộc"
    }

    fun accountPrefixFor(productType: String): String = when (productType) {
        "TIET_KIEM_TRA_LAI_THANG" -> "TKTL-"
        "TICH_LUY_GUI_GOP" -> "TLGG-"
        else -> "TKPL-"
    }

    fun calculateExpectedInterest(
        principal: BigDecimal,
        annualRatePercent: BigDecimal,
        termMonths: Int
    ): BigDecimal {
        require(principal > BigDecimal.ZERO) { "Số tiền gửi phải lớn hơn 0" }
        require(termMonths > 0) { "Kỳ hạn gửi phải lớn hơn 0 tháng" }
        return principal
            .multiply(annualRatePercent)
            .divide(HUNDRED, 6, RoundingMode.HALF_UP)
            .multiply(BigDecimal.valueOf(termMonths.toLong()))
            .divide(TWELVE, 0, RoundingMode.HALF_UP)
    }

    fun calculateSettlement(
        principal: BigDecimal,
        expectedInterest: BigDecimal,
        startDate: LocalDate,
        maturityDate: LocalDate,
        settlementDate: LocalDate
    ): SettlementCalculation {
        val isEarly = settlementDate.isBefore(maturityDate)
        val interestEarned = if (isEarly) {
            val daysHeld = maxOf(1L, ChronoUnit.DAYS.between(startDate, settlementDate))
            principal
                .multiply(NON_TERM_RATE)
                .divide(HUNDRED, 6, RoundingMode.HALF_UP)
                .multiply(BigDecimal.valueOf(daysHeld))
                .divide(DAYS_IN_YEAR, 0, RoundingMode.HALF_UP)
        } else {
            expectedInterest.setScale(0, RoundingMode.HALF_UP)
        }
        val cleanPrincipal = principal.setScale(0, RoundingMode.HALF_UP)
        return SettlementCalculation(
            earlySettlement = isEarly,
            interestEarned = interestEarned,
            totalPayout = cleanPrincipal.add(interestEarned)
        )
    }

    fun calculatePartialWithdraw(
        currentPrincipal: BigDecimal,
        withdrawAmount: BigDecimal,
        annualRatePercent: BigDecimal,
        termMonths: Int,
        startDate: LocalDate,
        withdrawDate: LocalDate
    ): PartialWithdrawCalculation {
        require(withdrawAmount > BigDecimal.ZERO) { "Số tiền rút phải lớn hơn 0" }
        val remainingPrincipal = currentPrincipal.setScale(0, RoundingMode.HALF_UP)
            .subtract(withdrawAmount.setScale(0, RoundingMode.HALF_UP))
        require(remainingPrincipal >= MIN_REMAINING_PRINCIPAL) {
            "Số dư gốc còn lại sau khi rút (${remainingPrincipal.toPlainString()} VND) phải tối thiểu ${MIN_REMAINING_PRINCIPAL.toPlainString()} VND. Nếu muốn rút toàn bộ, vui lòng chọn Tất Toán Sổ."
        }
        val daysHeld = maxOf(1L, ChronoUnit.DAYS.between(startDate, withdrawDate))
        val withdrawnInterest = withdrawAmount
            .multiply(NON_TERM_RATE)
            .divide(HUNDRED, 6, RoundingMode.HALF_UP)
            .multiply(BigDecimal.valueOf(daysHeld))
            .divide(DAYS_IN_YEAR, 0, RoundingMode.HALF_UP)
        val newExpected = calculateExpectedInterest(remainingPrincipal, annualRatePercent, termMonths)
        return PartialWithdrawCalculation(
            remainingPrincipal = remainingPrincipal,
            withdrawnInterest = withdrawnInterest,
            totalPayout = withdrawAmount.setScale(0, RoundingMode.HALF_UP).add(withdrawnInterest),
            newExpectedInterest = newExpected
        )
    }

    fun calculateDailyAccrualIncrement(principal: BigDecimal, annualRatePercent: BigDecimal): BigDecimal =
        principal
            .multiply(annualRatePercent)
            .divide(HUNDRED, 8, RoundingMode.HALF_UP)
            .divide(DAYS_IN_YEAR, 2, RoundingMode.HALF_UP)
}
