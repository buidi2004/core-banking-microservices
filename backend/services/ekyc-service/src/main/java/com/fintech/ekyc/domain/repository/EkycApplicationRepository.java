package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.EkycApplicationEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface EkycApplicationRepository extends JpaRepository<EkycApplicationEntity, String> {

    Optional<EkycApplicationEntity> findTopByUserIdOrderByCreatedAtDesc(String userId);

    List<EkycApplicationEntity> findByVerificationStatusOrderByCreatedAtAsc(String verificationStatus);

    List<EkycApplicationEntity> findAllByOrderByCreatedAtDesc();

    List<EkycApplicationEntity> findByVerificationStatusOrderByCreatedAtDesc(String verificationStatus);

    Optional<EkycApplicationEntity> findFirstByDocumentNumberAndUserIdNot(String documentNumber, String userId);

    long deleteByUserId(String userId);
}
