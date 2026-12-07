package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.EkycReviewLabelEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface EkycReviewLabelRepository extends JpaRepository<EkycReviewLabelEntity, String> {
    List<EkycReviewLabelEntity> findByApplicationId(String applicationId);
}
