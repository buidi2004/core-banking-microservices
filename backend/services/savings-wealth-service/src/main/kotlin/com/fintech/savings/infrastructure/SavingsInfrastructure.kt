package com.fintech.savings.infrastructure

import com.fasterxml.jackson.annotation.JsonAlias
import com.fintech.savings.application.PaymentBridgePort
import com.fintech.savings.application.PaymentTxResult
import com.fintech.savings.domain.SavingsAccountEntity
import com.fintech.savings.domain.SavingsRepositoryPort
import jakarta.persistence.*
import org.springframework.beans.factory.annotation.Value
import org.springframework.data.jpa.repository.JpaRepository
import org.springframework.http.MediaType
import org.springframework.stereotype.Component
import org.springframework.stereotype.Repository
import org.springframework.web.client.RestClient
import java.math.BigDecimal
import java.time.Instant
import java.time.LocalDate
import java.util.UUID

@Entity
@Table(
    name = "savings_accounts",
    indexes = [
        Index(name = "idx_savings_user", columnList = "user_id"),
        Index(name = "idx_savings_account_num", columnList = "account_number", unique = true),
        Index(name = "idx_savings_status", columnList = "status")
    ]
)
class SavingsJpaEntity(
    @Id
    @Column(name = "id", nullable = false)
    var id: UUID = UUID.randomUUID(),

    @Column(name = "user_id", length = 64, nullable = false)
    var userId: String = "",

    @Column(name = "wallet_id", length = 64, nullable = false)
    var walletId: String = "",

    @Column(name = "account_number", length = 50, nullable = false, unique = true)
    var accountNumber: String = "",

    @Column(name = "product_type", length = 50, nullable = false)
    var productType: String = "",

    @Column(name = "product_name", length = 120, nullable = false)
    var productName: String = "",

    @Column(name = "principal", precision = 19, scale = 2, nullable = false)
    var principal: BigDecimal = BigDecimal.ZERO,

    @Column(name = "interest_rate", precision = 5, scale = 2, nullable = false)
    var interestRate: BigDecimal = BigDecimal.ZERO,

    @Column(name = "term_months", nullable = false)
    var termMonths: Int = 12,

    @Column(name = "expected_interest", precision = 19, scale = 2, nullable = false)
    var expectedInterest: BigDecimal = BigDecimal.ZERO,

    @Column(name = "accrued_interest", precision = 19, scale = 2, nullable = false)
    var accruedInterest: BigDecimal = BigDecimal.ZERO,

    @Column(name = "rollover_type", length = 40, nullable = false)
    var rolloverType: String = "AUTO_ROLLOVER_ALL",

    @Column(name = "status", length = 24, nullable = false)
    var status: String = "ACTIVE",

    @Column(name = "start_date", nullable = false)
    var startDate: LocalDate = LocalDate.now(),

    @Column(name = "maturity_date", nullable = false)
    var maturityDate: LocalDate = LocalDate.now(),

    @Column(name = "settled_date")
    var settledDate: Instant? = null,

    @Column(name = "settled_amount", precision = 19, scale = 2)
    var settledAmount: BigDecimal? = null,

    @Column(name = "idempotency_key", length = 128, unique = true)
    var idempotencyKey: String? = null,

    @Column(name = "created_at", nullable = false, updatable = false)
    var createdAt: Instant = Instant.now(),

    @Column(name = "updated_at", nullable = false)
    var updatedAt: Instant = Instant.now()
)

@Repository
interface SpringDataSavingsRepository : JpaRepository<SavingsJpaEntity, UUID> {
    fun findByUserIdOrderByCreatedAtDesc(userId: String): List<SavingsJpaEntity>
    fun findByIdAndUserId(id: UUID, userId: String): SavingsJpaEntity?
    fun findByAccountNumberAndUserId(accountNumber: String, userId: String): SavingsJpaEntity?
    fun findByAccountNumber(accountNumber: String): SavingsJpaEntity?
    fun findByStatus(status: String): List<SavingsJpaEntity>
    fun findByIdempotencyKey(idempotencyKey: String): SavingsJpaEntity?
}

@Component
class JpaSavingsRepositoryAdapter(
    private val jpa: SpringDataSavingsRepository
) : SavingsRepositoryPort {

    override fun save(entity: SavingsAccountEntity): SavingsAccountEntity =
        toDomain(jpa.save(toJpa(entity)))

    override fun findByUserIdOrderByCreatedAtDesc(userId: String): List<SavingsAccountEntity> =
        jpa.findByUserIdOrderByCreatedAtDesc(userId).map(::toDomain)

    override fun findAll(): List<SavingsAccountEntity> =
        jpa.findAll().sortedByDescending { it.createdAt }.map(::toDomain)

    override fun findByStatus(status: String): List<SavingsAccountEntity> =
        jpa.findByStatus(status).map(::toDomain)

    override fun findByIdempotencyKey(idempotencyKey: String): SavingsAccountEntity? =
        jpa.findByIdempotencyKey(idempotencyKey)?.let(::toDomain)

    override fun findByIdOrAccountNumberAndUserId(
        idOrAccountNumber: String,
        userId: String
    ): SavingsAccountEntity? {
        val trimmed = idOrAccountNumber.trim()
        if (trimmed.isEmpty()) return null
        runCatching { UUID.fromString(trimmed) }.getOrNull()?.let { uuid ->
            jpa.findByIdAndUserId(uuid, userId)?.let { return toDomain(it) }
        }
        return jpa.findByAccountNumberAndUserId(trimmed, userId)?.let(::toDomain)
    }

    override fun findByIdOrAccountNumber(idOrAccountNumber: String): SavingsAccountEntity? {
        val trimmed = idOrAccountNumber.trim()
        if (trimmed.isEmpty()) return null
        runCatching { UUID.fromString(trimmed) }.getOrNull()?.let { uuid ->
            jpa.findById(uuid).orElse(null)?.let { return toDomain(it) }
        }
        return jpa.findByAccountNumber(trimmed)?.let(::toDomain)
    }

    private fun toJpa(d: SavingsAccountEntity) = SavingsJpaEntity(
        id = d.id,
        userId = d.userId,
        walletId = d.walletId,
        accountNumber = d.accountNumber,
        productType = d.productType,
        productName = d.productName,
        principal = d.principal,
        interestRate = d.interestRate,
        termMonths = d.termMonths,
        expectedInterest = d.expectedInterest,
        accruedInterest = d.accruedInterest,
        rolloverType = d.rolloverType,
        status = d.status,
        startDate = d.startDate,
        maturityDate = d.maturityDate,
        settledDate = d.settledDate,
        settledAmount = d.settledAmount,
        idempotencyKey = d.idempotencyKey,
        createdAt = d.createdAt,
        updatedAt = d.updatedAt
    )

    private fun toDomain(e: SavingsJpaEntity) = SavingsAccountEntity(
        id = e.id,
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
        maturityDate = e.maturityDate,
        settledDate = e.settledDate,
        settledAmount = e.settledAmount,
        idempotencyKey = e.idempotencyKey,
        createdAt = e.createdAt,
        updatedAt = e.updatedAt
    )
}

data class BridgeApiEnvelope<T>(
    val success: Boolean = false,
    val message: String? = null,
    val data: T? = null
)

data class WalletLookupData(
    @JsonAlias("walletId")
    val id: String? = null
)

data class PolyglotTxData(
    val transactionId: String = "",
    val transactionCode: String = "",
    val walletId: String? = null,
    val balanceAfter: Long? = null,
    val status: String = ""
)

@Component
class HttpPaymentBridgeClient(
    @Value("\${payment.service.url:http://payment-service:8083}") paymentServiceUrl: String,
    @Value("\${wallet.service.url:http://wallet-service:8082}") walletServiceUrl: String,
    @Value("\${internal.api.key:senhong-internal-chatbot-key-2026}") private val internalApiKey: String
) : PaymentBridgePort {

    private val paymentClient = RestClient.builder().baseUrl(paymentServiceUrl).build()
    private val walletClient = RestClient.builder().baseUrl(walletServiceUrl).build()

    override fun resolveWalletId(userId: String): String? {
        val resp = runCatching {
            walletClient.get()
                .uri("/api/v1/wallets/me")
                .header("X-User-Id", userId)
                .header("X-Internal-Key", internalApiKey)
                .retrieve()
                .body(WalletLookupEnvelope::class.java)
        }.getOrNull()
        return resp?.data?.id
    }

    override fun debitWallet(
        referenceCode: String,
        userId: String,
        walletId: String,
        amountVnd: Long,
        idempotencyKey: String,
        note: String
    ): PaymentTxResult {
        val payload = mapOf(
            "referenceCode" to referenceCode,
            "userId" to userId,
            "walletId" to walletId,
            "amountVnd" to amountVnd,
            "feeVnd" to 0L,
            "txType" to "SAVINGS_DEPOSIT",
            "currency" to "VND",
            "idempotencyKey" to idempotencyKey,
            "note" to note
        )
        val res = paymentClient.post()
            .uri("/api/v1/internal/payments/polyglot/debit")
            .contentType(MediaType.APPLICATION_JSON)
            .header("X-Internal-Key", internalApiKey)
            .header("X-Idempotency-Key", idempotencyKey)
            .body(payload)
            .retrieve()
            .body(PolyglotTxEnvelope::class.java)

        val d = res?.data ?: throw IllegalStateException(res?.message ?: "Trừ tiền ví thất bại")
        return PaymentTxResult(d.transactionId, d.transactionCode, d.walletId, d.balanceAfter, d.status)
    }

    override fun creditWallet(
        referenceCode: String,
        userId: String,
        walletId: String,
        amountVnd: Long,
        idempotencyKey: String,
        note: String,
        txType: String
    ): PaymentTxResult {
        val payload = mapOf(
            "referenceCode" to referenceCode,
            "userId" to userId,
            "walletId" to walletId,
            "amountVnd" to amountVnd,
            "txType" to txType,
            "currency" to "VND",
            "idempotencyKey" to idempotencyKey,
            "note" to note
        )
        val res = paymentClient.post()
            .uri("/api/v1/internal/payments/polyglot/credit")
            .contentType(MediaType.APPLICATION_JSON)
            .header("X-Internal-Key", internalApiKey)
            .header("X-Idempotency-Key", idempotencyKey)
            .body(payload)
            .retrieve()
            .body(PolyglotTxEnvelope::class.java)

        val d = res?.data ?: throw IllegalStateException(res?.message ?: "Cộng tiền ví thất bại")
        return PaymentTxResult(d.transactionId, d.transactionCode, d.walletId, d.balanceAfter, d.status)
    }

    private class WalletLookupEnvelope {
        var success: Boolean = false
        var data: WalletLookupData? = null
    }

    private class PolyglotTxEnvelope {
        var success: Boolean = false
        var message: String? = null
        var data: PolyglotTxData? = null
    }
}
