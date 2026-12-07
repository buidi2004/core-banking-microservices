package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.BiometricTemplateGalleryEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface BiometricTemplateGalleryRepository extends JpaRepository<BiometricTemplateGalleryEntity, String> {

    List<BiometricTemplateGalleryEntity> findByUserIdAndActiveTrueOrderByCreatedAtDesc(String userId);

    List<BiometricTemplateGalleryEntity> findByModelVersionAndActiveTrueAndUserIdNot(String modelVersion, String userId);
}
