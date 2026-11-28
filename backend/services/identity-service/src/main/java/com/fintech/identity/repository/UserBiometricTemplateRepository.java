package com.fintech.identity.repository;

import com.fintech.identity.domain.entity.UserBiometricTemplateEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface UserBiometricTemplateRepository extends JpaRepository<UserBiometricTemplateEntity, String> {
}
