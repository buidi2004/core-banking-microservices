package com.senhong.bank.core.model

import java.math.BigDecimal
import java.time.Instant

/**
 * Domain entities dùng BigDecimal cho toàn bộ tiền tệ (tuyệt đối không dùng Double)
 * và Instant (ISO-8601 UTC) cho thời gian, khớp quy ước Core Banking Backend.
 */
data class UserEntity(
    val id: String,
    val phoneNumber: String,
    val fullName: String,
    val email: String? = null,
    val avatarUrl: String? = null,
    val kycLevel: Int = 0,
    val kycStatus: String = "UNVERIFIED",
)

data class WalletEntity(
    val id: String,
    val userId: String,
    val accountNumber: String,
    val balance: BigDecimal,
    val availableBalance: BigDecimal,
    val overdraftLimit: BigDecimal = BigDecimal.ZERO,
    val dailyLimit: BigDecimal = BigDecimal("50000000"),
    val dailySpent: BigDecimal = BigDecimal.ZERO,
    val ecomDailyLimit: BigDecimal = BigDecimal("50000000"),
    val atmDailyLimit: BigDecimal = BigDecimal("50000000"),
    val currency: String = "VND",
    val status: String = "ACTIVE",
)

data class TransactionEntity(
    val id: String,
    val walletId: String,
    val type: String,
    val amount: BigDecimal,
    val fee: BigDecimal = BigDecimal.ZERO,
    val currency: String = "VND",
    val status: String,
    val description: String? = null,
    val counterpartyName: String? = null,
    val counterpartyAccount: String? = null,
    val createdAt: Instant,
)
