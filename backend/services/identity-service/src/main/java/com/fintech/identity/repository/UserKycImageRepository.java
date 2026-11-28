package com.fintech.identity.repository;

import com.fintech.identity.domain.entity.UserKycImageEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface UserKycImageRepository extends JpaRepository<UserKycImageEntity, String> {
}
