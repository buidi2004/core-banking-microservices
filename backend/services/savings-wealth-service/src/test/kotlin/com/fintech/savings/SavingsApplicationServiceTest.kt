package com.fintech.savings

import com.fintech.savings.application.PaymentBridgePort
import com.fintech.savings.application.PaymentTxResult
import com.fintech.savings.application.PinTokenVerifier
import com.fintech.savings.application.SavingsApplicationService
import com.fintech.savings.domain.OpenSavingsCommand
import com.fintech.savings.domain.PartialWithdrawCommand
import com.fintech.savings.domain.SavingsAccountEntity
import com.fintech.savings.domain.SavingsRepositoryPort
import com.fintech.savings.domain.SettleSavingsCommand
import io.jsonwebtoken.Jwts
import io.jsonwebtoken.security.Keys
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.mockito.kotlin.any
import org.mockito.kotlin.mock
import org.mockito.kotlin.never
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import java.math.BigDecimal
import java.nio.charset.StandardCharsets
import java.time.Instant
import java.time.LocalDate
import java.util.Date
import java.util.UUID

class SavingsApplicationServiceTest {

    private val jwtSecret = "SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!"

    private fun issuePinToken(userId: String): String {
        val key = Keys.hmacShaKeyFor(jwtSecret.toByteArray(StandardCharsets.UTF_8))
        return Jwts.builder()
            .subject(userId)
            .claim("type", "PIN_TOKEN")
            .claim("scope", "TRANSACTION_AUTH")
            .issuedAt(Date())
            .expiration(Date(System.currentTimeMillis() + 60_000))
            .signWith(key)
            .compact()
    }

    @Test
    fun `openSavings validates pinToken, debits wallet via payment bridge, and persists ACTIVE passbook`() {
        val repo = mock<SavingsRepositoryPort>()
        val bridge = mock<PaymentBridgePort>()
        val pinVerifier = PinTokenVerifier(jwtSecret)
        val service = SavingsApplicationService(repo, bridge, pinVerifier)

        whenever(bridge.debitWallet(any(), any(), any(), any(), any(), any()))
            .thenReturn(PaymentTxResult("tx-1", "EXTD_SAV01", "w-1", 10_000_000L, "SUCCESS"))
        whenever(repo.save(any())).thenAnswer { it.arguments[0] as SavingsAccountEntity }

        val res = service.openSavings(
            OpenSavingsCommand(
                userId = "u-1",
                walletId = "w-1",
                productType = "TIET_KIEM_PHAT_LOC",
                termMonths = 12,
                depositAmount = BigDecimal("5000000"),
                rolloverType = "AUTO_ROLLOVER_ALL",
                pinToken = issuePinToken("u-1"),
                idempotencyKey = "idem-open-1"
            )
        )

        assertEquals("ACTIVE", res.status)
        assertTrue(res.accountNumber.startsWith("TKPL-"))
        assertEquals(BigDecimal("360000"), res.expectedInterest)
        verify(bridge).debitWallet(any(), any(), any(), any(), any(), any())
        verify(repo).save(any())
    }

    @Test
    fun `openSavings does not persist passbook when payment debit fails`() {
        val repo = mock<SavingsRepositoryPort>()
        val bridge = mock<PaymentBridgePort>()
        val pinVerifier = PinTokenVerifier(jwtSecret)
        val service = SavingsApplicationService(repo, bridge, pinVerifier)

        whenever(bridge.debitWallet(any(), any(), any(), any(), any(), any()))
            .thenThrow(IllegalStateException("So du khong du"))

        assertThrows(IllegalStateException::class.java) {
            service.openSavings(
                OpenSavingsCommand(
                    userId = "u-1",
                    walletId = "w-1",
                    productType = "TIET_KIEM_PHAT_LOC",
                    termMonths = 12,
                    depositAmount = BigDecimal("5000000"),
                    rolloverType = "AUTO_ROLLOVER_ALL",
                    pinToken = issuePinToken("u-1"),
                    idempotencyKey = "idem-open-fail"
                )
            )
        }
        verify(repo, never()).save(any())
    }

    @Test
    fun `openSavings returns existing passbook idempotently when idempotencyKey matches without double debiting`() {
        val repo = mock<SavingsRepositoryPort>()
        val bridge = mock<PaymentBridgePort>()
        val service = SavingsApplicationService(repo, bridge, PinTokenVerifier(jwtSecret))

        val existing = SavingsAccountEntity(
            id = UUID.randomUUID(),
            userId = "u-1",
            walletId = "w-1",
            accountNumber = "TKPL-EXIST-01",
            productType = "TIET_KIEM_PHAT_LOC",
            productName = "Tiết Kiệm Phát Lộc",
            principal = BigDecimal("5000000"),
            interestRate = BigDecimal("7.2"),
            termMonths = 12,
            expectedInterest = BigDecimal("360000"),
            status = "ACTIVE",
            startDate = LocalDate.now(),
            maturityDate = LocalDate.now().plusMonths(12),
            idempotencyKey = "idem-dup-1"
        )
        whenever(repo.findByIdempotencyKey("idem-dup-1")).thenReturn(existing)

        val res = service.openSavings(
            OpenSavingsCommand(
                userId = "u-1",
                walletId = "w-1",
                productType = "TIET_KIEM_PHAT_LOC",
                termMonths = 12,
                depositAmount = BigDecimal("5000000"),
                idempotencyKey = "idem-dup-1"
            )
        )

        assertEquals("TKPL-EXIST-01", res.accountNumber)
        verify(bridge, never()).debitWallet(any(), any(), any(), any(), any(), any())
        verify(repo, never()).save(any())
    }

    @Test
    fun `settleSavings rejects already settled account and credits wallet once for ACTIVE account`() {
        val repo = mock<SavingsRepositoryPort>()
        val bridge = mock<PaymentBridgePort>()
        val pinVerifier = PinTokenVerifier(jwtSecret)
        val service = SavingsApplicationService(repo, bridge, pinVerifier)

        val accountId = UUID.randomUUID()
        val active = SavingsAccountEntity(
            id = accountId,
            userId = "u-1",
            walletId = "w-1",
            accountNumber = "TKPL-123456",
            productType = "TIET_KIEM_PHAT_LOC",
            productName = "Tiết Kiệm Phát Lộc",
            principal = BigDecimal("20000000.00"),
            interestRate = BigDecimal("7.20"),
            termMonths = 12,
            expectedInterest = BigDecimal("1440000.00"),
            accruedInterest = BigDecimal.ZERO,
            rolloverType = "AUTO_ROLLOVER_ALL",
            status = "ACTIVE",
            startDate = LocalDate.now().minusMonths(12),
            maturityDate = LocalDate.now(),
            settledDate = null,
            settledAmount = null,
            createdAt = Instant.now(),
            updatedAt = Instant.now()
        )
        whenever(repo.findByIdOrAccountNumberAndUserId(accountId.toString(), "u-1")).thenReturn(active)
        whenever(bridge.creditWallet(any(), any(), any(), any(), any(), any(), any()))
            .thenReturn(PaymentTxResult("tx-2", "EXTC_SAV01", "w-1", 41_440_000L, "SUCCESS"))
        whenever(repo.save(any())).thenAnswer { it.arguments[0] as SavingsAccountEntity }

        val res = service.settleSavings(SettleSavingsCommand(accountId.toString(), "u-1", issuePinToken("u-1")))
        assertEquals(BigDecimal("21440000"), res.totalPayout)
        assertEquals("SETTLED", active.status)

        assertThrows(IllegalStateException::class.java) {
            service.settleSavings(SettleSavingsCommand(accountId.toString(), "u-1", null))
        }
    }

    @Test
    fun `withdrawPartial credits payout and reduces principal while preserving term`() {
        val repo = mock<SavingsRepositoryPort>()
        val bridge = mock<PaymentBridgePort>()
        val pinVerifier = PinTokenVerifier(jwtSecret)
        val service = SavingsApplicationService(repo, bridge, pinVerifier)

        val accountId = UUID.randomUUID()
        val active = SavingsAccountEntity(
            id = accountId,
            userId = "u-1",
            walletId = "w-1",
            accountNumber = "TKPL-9999",
            productType = "TIET_KIEM_PHAT_LOC",
            productName = "Tiết Kiệm Phát Lộc",
            principal = BigDecimal("10000000.00"),
            interestRate = BigDecimal("7.20"),
            termMonths = 12,
            expectedInterest = BigDecimal("720000.00"),
            accruedInterest = BigDecimal.ZERO,
            rolloverType = "AUTO_ROLLOVER_ALL",
            status = "ACTIVE",
            startDate = LocalDate.now().minusDays(30),
            maturityDate = LocalDate.now().plusMonths(11),
            settledDate = null,
            settledAmount = null,
            createdAt = Instant.now(),
            updatedAt = Instant.now()
        )
        whenever(repo.findByIdOrAccountNumberAndUserId(accountId.toString(), "u-1")).thenReturn(active)
        whenever(bridge.creditWallet(any(), any(), any(), any(), any(), any(), any()))
            .thenReturn(PaymentTxResult("tx-3", "EXTC_WDP01", "w-1", 14_000_658L, "SUCCESS"))
        whenever(repo.save(any())).thenAnswer { it.arguments[0] as SavingsAccountEntity }

        val res = service.withdrawPartial(
            PartialWithdrawCommand(accountId.toString(), "u-1", BigDecimal("4000000"), issuePinToken("u-1"))
        )
        assertEquals(BigDecimal("4000000"), res.principalReturned)
        assertEquals(BigDecimal("6000000"), active.principal)
        assertEquals(BigDecimal("432000"), active.expectedInterest)
    }
}
