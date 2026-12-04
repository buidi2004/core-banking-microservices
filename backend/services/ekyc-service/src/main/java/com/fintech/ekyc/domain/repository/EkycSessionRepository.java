package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.EkycSessionEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EkycSessionRepository extends JpaRepository<EkycSessionEntity, String> {

    long deleteByUserId(String userId);
}
