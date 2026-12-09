package com.fintech.wallet.infrastructure.persistence.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "wallet_internal_operations")
@Getter
@Setter
@NoArgsConstructor
public class WalletInternalOperationEntity {

    @Id
    @Column(name = "idempotency_key", nullable = false, length = 255)
    private String idempotencyKey;

    @Column(name = "wallet_id", nullable = false, length = 36)
    private String walletId;

    @Column(name = "operation_type", nullable = false, length = 16)
    private String operationType;

    @Column(name = "transaction_id", nullable = false, length = 100)
    private String transactionId;

    @Column(name = "amount", nullable = false)
    private long amount;

    @Column(name = "operation_status", nullable = false, length = 16)
    private String operationStatus;

    @Column(name = "balance_after")
    private Long balanceAfter;
}
