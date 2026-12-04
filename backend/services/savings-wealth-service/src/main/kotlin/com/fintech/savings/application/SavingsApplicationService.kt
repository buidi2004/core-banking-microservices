package com.fintech.savings.application

import com.fintech.savings.domain.*
import io.jsonwebtoken.Jwts
import io.jsonwebtoken.security.Keys
import org.springframework.beans.factory.annotation.Value
import org.springframework.stereotype.Component
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import java.math.BigDecimal
import java.nio.charset.StandardCharsets
import java.time.Instant
import java.time.LocalDate
import java.util.UUID

data class PaymentTxResult(
    val transactionId: String,
    val transactionCode: String,
    val walletId: String?,
    val balanceAfter: Long?,
    val status: String
)

interface PaymentBridgePort {
    fun resolveWalletId(userId: String): String?
    fun debitWallet(
        referenceCode: String,
        userId: String,
        walletId: String,
        amountVnd: Long,
        idempotencyKey: String,
        note: String
    ): PaymentTxResult

    fun creditWallet(
        referenceCode: String,
        userId: String,
        walletId: String,
        amountVnd: Long,
        idempotencyKey: String,
        note: String,
        txType: String = "SAVINGS_SETTLE"
    ): PaymentTxResult
}

@Component
class PinTokenVerifier(
    @Value("\${wallet.jwt.secret:SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!}")
    private val jwtSecret: String
) {
    fun validate(userId: String, pinToken: String?) {
        if (pinToken.isNullOrBlank()) return
        if (jwtSecret.isBlank()) {
            throw IllegalArgumentException("JWT secret not configured for PIN token validation")
        }
        try {
            val key = Keys.hmacShaKeyFor(jwtSecret.toByteArray(StandardCharsets.UTF_8))
            val claims = Jwts.parser()
                .verifyWith(key)
                .build()
                .parseSignedClaims(pinToken)
                .payload

            val tokenType = claims["type"]?.toString()
            val scope = claims["scope"]?.toString()
            val subject = claims.subject

            val validType = tokenType == "PIN_TOKEN" || tokenType == "BIOMETRIC_TOKEN"
            val validScope = scope == "TRANSACTION_AUTH"
            val validUser = subject == userId

            if (!validType || !validScope || !validUser) {
                throw IllegalArgumentException("Mã PIN không hợp lệ hoặc không khớp người dùng")
            }
        } catch (ex: IllegalArgumentException) {
            throw ex
        } catch (ex: Exception) {
            throw IllegalArgumentException("Mã PIN không hợp lệ hoặc đã hết hạn xác thực", ex)
        }
    }
}

@Service
class SavingsApplicationService(
    private val repository: SavingsRepositoryPort,
    private val paymentBridge: PaymentBridgePort,
    private val pinTokenVerifier: PinTokenVerifier
) {
    fun getProducts(): List<SavingsProductDto> = SavingsCalculator.products()

    @Transactional
    fun openSavings(cmd: OpenSavingsCommand): SavingsAccountResponse {
        pinTokenVerifier.validate(cmd.userId, cmd.pinToken)

        val trimmedIdem = cmd.idempotencyKey?.trim()?.takeIf { it.isNotBlank() }
        if (trimmedIdem != null) {
            repository.findByIdempotencyKey(trimmedIdem)?.let { existing ->
                return toResponse(existing)
            }
        }

        val minDeposit = SavingsCalculator.minDepositFor(cmd.productType)
        if (cmd.depositAmount < minDeposit) {
            throw IllegalArgumentException("Số tiền gửi tối thiểu cho gói này là ${minDeposit.toPlainString()} VND")
        }

        val effectiveWalletId = cmd.walletId?.takeIf { it.isNotBlank() }
            ?: paymentBridge.resolveWalletId(cmd.userId)
            ?: throw IllegalArgumentException("Không tìm thấy ví cho người dùng ${cmd.userId}")

        val rate = SavingsCalculator.rateForMonths(cmd.termMonths)
        val expectedInterest = SavingsCalculator.calculateExpectedInterest(
            principal = cmd.depositAmount,
            annualRatePercent = rate,
            termMonths = cmd.termMonths
        )

        val accountNumber = SavingsCalculator.accountPrefixFor(cmd.productType) + System.currentTimeMillis()
        val idemKey = trimmedIdem ?: "idem:sav:open:${cmd.userId}:${UUID.randomUUID()}"

        paymentBridge.debitWallet(
            referenceCode = accountNumber,
            userId = cmd.userId,
            walletId = effectiveWalletId,
            amountVnd = cmd.depositAmount.longValueExact(),
            idempotencyKey = idemKey,
            note = "Mo so tiet kiem $accountNumber (${SavingsCalculator.productNameFor(cmd.productType)})"
        )

        val startDate = LocalDate.now()
        val maturityDate = startDate.plusMonths(cmd.termMonths.toLong())
        val entity = SavingsAccountEntity(
            id = UUID.randomUUID(),
            userId = cmd.userId,
            walletId = effectiveWalletId,
            accountNumber = accountNumber,
            productType = cmd.productType,
            productName = SavingsCalculator.productNameFor(cmd.productType),
            principal = cmd.depositAmount,
            interestRate = rate,
            termMonths = cmd.termMonths,
            expectedInterest = expectedInterest,
            accruedInterest = BigDecimal.ZERO,
            rolloverType = cmd.rolloverType?.takeIf { it.isNotBlank() } ?: "AUTO_ROLLOVER_ALL",
            status = "ACTIVE",
            startDate = startDate,
            maturityDate = maturityDate,
            idempotencyKey = trimmedIdem
        )

        return toResponse(repository.save(entity))
    }

    fun getUserSavings(userId: String): List<SavingsAccountResponse> =
        repository.findByUserIdOrderByCreatedAtDesc(userId).map(::toResponse)

    fun getAllSavingsAccounts(): List<SavingsAccountResponse> =
        repository.findAll().map(::toResponse)

    fun getSavingsDetail(idOrNumber: String, userId: String): SavingsAccountResponse {
        val entity = repository.findByIdOrAccountNumberAndUserId(idOrNumber, userId)
            ?: throw NoSuchElementException("Không tìm thấy sổ tiết kiệm: $idOrNumber")
        return toResponse(entity)
    }

    @Transactional
    fun settleSavings(cmd: SettleSavingsCommand): SettleSavingsResponse {
        pinTokenVerifier.validate(cmd.userId, cmd.pinToken)

        val entity = repository.findByIdOrAccountNumberAndUserId(cmd.accountIdOrNumber, cmd.userId)
            ?: throw NoSuchElementException("Không tìm thấy sổ tiết kiệm: ${cmd.accountIdOrNumber}")

        if (entity.status != "ACTIVE") {
            throw IllegalStateException("Sổ tiết kiệm đã tất toán hoặc không ở trạng thái hiệu lực")
        }

        val calc = SavingsCalculator.calculateSettlement(
            principal = entity.principal,
            expectedInterest = entity.expectedInterest,
            startDate = entity.startDate,
            maturityDate = entity.maturityDate,
            settlementDate = LocalDate.now()
        )
        val idemKey = cmd.idempotencyKey?.takeIf { it.isNotBlank() }
            ?: "idem:sav:settle:${entity.accountNumber}"

        paymentBridge.creditWallet(
            referenceCode = entity.accountNumber,
            userId = cmd.userId,
            walletId = entity.walletId,
            amountVnd = calc.totalPayout.longValueExact(),
            idempotencyKey = idemKey,
            note = "Tat toan so tiet kiem ${entity.accountNumber}",
            txType = "SAVINGS_SETTLE"
        )

        entity.status = "SETTLED"
        entity.settledDate = Instant.now()
        entity.settledAmount = calc.totalPayout
        entity.accruedInterest = calc.interestEarned
        entity.updatedAt = Instant.now()
        repository.save(entity)

        return SettleSavingsResponse(
            accountNumber = entity.accountNumber,
            earlySettlement = calc.earlySettlement,
            principalReturned = entity.principal.setScale(0),
            interestEarned = calc.interestEarned,
            totalPayout = calc.totalPayout,
            creditedToWallet = entity.walletId,
            message = if (calc.earlySettlement)
                "Tất toán trước hạn thành công (áp dụng lãi suất không kỳ hạn 0.2%/năm)"
            else
                "Tất toán đúng hạn thành công trọn vẹn tiền gốc và lãi"
        )
    }

    @Transactional
    fun withdrawPartial(cmd: PartialWithdrawCommand): SettleSavingsResponse {
        val entity = if (cmd.adminOverride) {
            repository.findByIdOrAccountNumber(cmd.accountIdOrNumber)
        } else {
            repository.findByIdOrAccountNumberAndUserId(cmd.accountIdOrNumber, cmd.userId)
        } ?: throw NoSuchElementException("Không tìm thấy sổ tiết kiệm: ${cmd.accountIdOrNumber}")

        if (!cmd.adminOverride) {
            pinTokenVerifier.validate(entity.userId, cmd.pinToken)
        }

        if (entity.status != "ACTIVE") {
            throw IllegalStateException("Sổ tiết kiệm không ở trạng thái hiệu lực (ACTIVE)")
        }

        val calc = SavingsCalculator.calculatePartialWithdraw(
            currentPrincipal = entity.principal,
            withdrawAmount = cmd.withdrawAmount,
            annualRatePercent = entity.interestRate,
            termMonths = entity.termMonths,
            startDate = entity.startDate,
            withdrawDate = LocalDate.now()
        )

        val idemKey = cmd.idempotencyKey?.takeIf { it.isNotBlank() }
            ?: "idem:sav:wdp:${entity.accountNumber}:${System.currentTimeMillis()}"

        paymentBridge.creditWallet(
            referenceCode = entity.accountNumber,
            userId = entity.userId,
            walletId = entity.walletId,
            amountVnd = calc.totalPayout.longValueExact(),
            idempotencyKey = idemKey,
            note = "Rut goc tung phan so tiet kiem ${entity.accountNumber}",
            txType = "SAVINGS_PARTIAL_WITHDRAW"
        )

        entity.principal = calc.remainingPrincipal
        entity.expectedInterest = calc.newExpectedInterest
        entity.updatedAt = Instant.now()
        repository.save(entity)

        return SettleSavingsResponse(
            accountNumber = entity.accountNumber,
            earlySettlement = true,
            principalReturned = cmd.withdrawAmount.setScale(0),
            interestEarned = calc.withdrawnInterest,
            totalPayout = calc.totalPayout,
            creditedToWallet = entity.walletId,
            message = "Rút gốc từng phần thành công theo Thông tư 04/2022/TT-NHNN. Phần gốc còn lại (${calc.remainingPrincipal.toPlainString()} VND) giữ nguyên lãi suất ${entity.interestRate}%/năm đến ngày đáo hạn."
        )
    }

    @Transactional
    fun accrueDailyInterest(): Map<String, Any> {
        val active = repository.findByStatus("ACTIVE")
        var updatedCount = 0
        var totalAccruedToday = BigDecimal.ZERO
        for (acc in active) {
            val inc = SavingsCalculator.calculateDailyAccrualIncrement(acc.principal, acc.interestRate)
            val capped = minOf(acc.expectedInterest, acc.accruedInterest.add(inc))
            acc.accruedInterest = capped
            acc.updatedAt = Instant.now()
            repository.save(acc)
            totalAccruedToday = totalAccruedToday.add(inc)
            updatedCount++
        }
        return mapOf(
            "processedAccounts" to updatedCount,
            "totalDailyAccrualVnd" to totalAccruedToday
        )
    }

    private fun toResponse(e: SavingsAccountEntity): SavingsAccountResponse =
        SavingsAccountResponse(
            id = e.id.toString(),
            userId = e.userId,
            walletId = e.walletId,
            accountNumber = e.accountNumber,
            productType = e.productType,
            productName = e.productName,
            principal = e.principal,
            interestRate = e.interestRate,
            termMonths = e.termMonths,
            expectedInterest = e.expectedInterest,
            accruedInterest = e.accruedInterest,
            rolloverType = e.rolloverType,
            status = e.status,
            startDate = e.startDate,
            maturityDate = e.maturityDate
        )
}
