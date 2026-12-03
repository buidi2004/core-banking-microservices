package com.fintech.notification.repository;

import com.fintech.notification.entity.BannerMedia;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface BannerMediaRepository extends JpaRepository<BannerMedia, UUID> {
}
