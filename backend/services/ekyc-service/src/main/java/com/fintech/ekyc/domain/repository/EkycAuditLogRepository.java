package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.EkycAuditLogEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface EkycAuditLogRepository extends JpaRepository<EkycAuditLogEntity, String> {

    List<EkycAuditLogEntity> findByUserIdOrderByCreatedAtDesc(String userId);
}
