package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.BiometricTemplateEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BiometricTemplateRepository extends JpaRepository<BiometricTemplateEntity, String> {

    long deleteByUserId(String userId);
}
