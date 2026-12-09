package com.fintech.wallet.repository;

import com.fintech.wallet.infrastructure.persistence.entity.WalletInternalOperationEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface WalletInternalOperationRepository extends JpaRepository<WalletInternalOperationEntity, String> {
}
