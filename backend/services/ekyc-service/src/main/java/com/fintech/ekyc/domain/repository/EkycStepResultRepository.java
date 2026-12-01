package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface EkycStepResultRepository extends JpaRepository<EkycStepResultEntity, String> {

    List<EkycStepResultEntity> findBySessionIdOrderByCreatedAtAsc(String sessionId);
}
