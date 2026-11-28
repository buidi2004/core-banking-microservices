package com.fintech.wallet.infrastructure.persistence.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "wallets")
public class WalletJpaEntity {

    @Id
    private String id;

    @Column(name = "user_id", nullable = false, unique = true)
    private String ownerId;

    @Column(name = "balance", nullable = false)
    private BigDecimal balance;

    @Column(name = "reserved_balance", nullable = false)
    private BigDecimal reservedBalance;

    @Column(name = "currency", nullable = false)
    private String currency;

    @Column(name = "status", nullable = false)
    private String status;

    @Column(name = "daily_limit")
    private Long dailyLimit;

    @Column(name = "daily_spent")
    private Long dailySpent;

    @Column(name = "last_reset_date")
    private LocalDate lastResetDate;

    @Column(name = "max_per_transaction")
    private Long maxPerTransaction;

    @Column(name = "ecom_daily_limit")
    private Long ecomDailyLimit;

    @Column(name = "atm_daily_limit")
    private Long atmDailyLimit;

    @Column(name = "overdraft_limit", nullable = false)
    private Long overdraftLimit;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Version
    private Long version;

    public String getId() {
        return id;
    }
    public void setId(String id) {
        this.id = id;
    }

    public String getOwnerId() {
        return ownerId;
    }
    public void setOwnerId(String ownerId) {
        this.ownerId = ownerId;
    }

    public BigDecimal getBalance() {
        return balance;
    }
    public void setBalance(BigDecimal balance) {
        this.balance = balance;
    }

    public BigDecimal getReservedBalance() {
        return reservedBalance;
    }
    public void setReservedBalance(BigDecimal reservedBalance) {
        this.reservedBalance = reservedBalance;
    }

    public String getCurrency() {
        return currency;
    }
    public void setCurrency(String currency) {
        this.currency = currency;
    }

    public String getStatus() {
        return status;
    }
    public void setStatus(String status) {
        this.status = status;
    }

    public Long getDailyLimit() {
        return dailyLimit;
    }
    public void setDailyLimit(Long dailyLimit) {
        this.dailyLimit = dailyLimit;
    }

    public Long getDailySpent() {
        return dailySpent;
    }
    public void setDailySpent(Long dailySpent) {
        this.dailySpent = dailySpent;
    }

    public LocalDate getLastResetDate() {
        return lastResetDate;
    }
    public void setLastResetDate(LocalDate lastResetDate) {
        this.lastResetDate = lastResetDate;
    }

    public Long getMaxPerTransaction() {
        return maxPerTransaction;
    }
    public void setMaxPerTransaction(Long maxPerTransaction) {
        this.maxPerTransaction = maxPerTransaction;
    }

    public Long getEcomDailyLimit() {
        return ecomDailyLimit;
    }
    public void setEcomDailyLimit(Long ecomDailyLimit) {
        this.ecomDailyLimit = ecomDailyLimit;
    }

    public Long getAtmDailyLimit() {
        return atmDailyLimit;
    }
    public void setAtmDailyLimit(Long atmDailyLimit) {
        this.atmDailyLimit = atmDailyLimit;
    }

    public Long getOverdraftLimit() {
        return overdraftLimit;
    }
    public void setOverdraftLimit(Long overdraftLimit) {
        this.overdraftLimit = overdraftLimit;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
    public void setUpdatedAt(Instant updatedAt) {
        this.updatedAt = updatedAt;
    }

    public Long getVersion() {
        return version;
    }
    public void setVersion(Long version) {
        this.version = version;
    }

    public WalletJpaEntity() {}

    public WalletJpaEntity(String id, String ownerId, BigDecimal balance, BigDecimal reservedBalance,
                           String currency, String status, Long dailyLimit, Long dailySpent,
                           Instant createdAt, Instant updatedAt, Long version) {
        this.id = id;
        this.ownerId = ownerId;
        this.balance = balance;
        this.reservedBalance = reservedBalance;
        this.currency = currency;
        this.status = status;
        this.dailyLimit = dailyLimit;
        this.dailySpent = dailySpent;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
        this.version = version;
    }
}
