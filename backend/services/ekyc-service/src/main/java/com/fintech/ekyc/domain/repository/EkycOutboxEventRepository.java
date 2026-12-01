package com.fintech.ekyc.domain.repository;

import com.fintech.ekyc.domain.entity.EkycOutboxEventEntity;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface EkycOutboxEventRepository extends JpaRepository<EkycOutboxEventEntity, String> {

    List<EkycOutboxEventEntity> findByStatusOrderByCreatedAtAsc(String status, Pageable pageable);
}
