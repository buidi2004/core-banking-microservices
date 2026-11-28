package com.fintech.identity.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * Lưu trữ ảnh eKYC (ảnh chip DG2, mặt trước/sau CCCD, selfie) theo userId
 * để người dùng vẫn có đầy đủ ảnh khi đăng nhập trên thiết bị mới.
 */
@Entity
@Table(name = "user_kyc_images")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class UserKycImageEntity {

    @Id
    @Column(name = "user_id", length = 36, nullable = false)
    private String userId;

    @Column(name = "chip_photo_b64", columnDefinition = "TEXT")
    private String chipPhotoB64;

    @Column(name = "front_image_b64", columnDefinition = "TEXT")
    private String frontImageB64;

    @Column(name = "back_image_b64", columnDefinition = "TEXT")
    private String backImageB64;

    @Column(name = "selfie_image_b64", columnDefinition = "TEXT")
    private String selfieImageB64;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private Instant updatedAt;
}
