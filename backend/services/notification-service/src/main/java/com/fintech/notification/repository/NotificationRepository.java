package com.fintech.notification.repository;

import com.fintech.notification.entity.Notification;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Collection;
import java.util.UUID;

@Repository
public interface NotificationRepository extends JpaRepository<Notification, UUID> {

    Page<Notification> findByUserId(String userId, Pageable pageable);

    Page<Notification> findByUserIdAndType(String userId, String type, Pageable pageable);

    Page<Notification> findByUserIdAndTypeIn(String userId, Collection<String> types, Pageable pageable);

    long countByUserIdAndReadFalse(String userId);

    /** Đếm notification đã phát cho 1 user theo transactionId + status (idempotency bền vững ở DB). */
    @Query(value = "SELECT count(*) FROM notifications "
            + "WHERE user_id = :userId AND data_payload->>'transactionId' = :transactionId "
            + "AND data_payload->>'status' = :status",
            nativeQuery = true)
    long countByUserAndTransaction(@Param("userId") String userId,
                                   @Param("transactionId") String transactionId,
                                   @Param("status") String status);

    /** Tìm notification của giao dịch theo transactionId + status để kiểm tra và làm giàu thông tin. */
    @Query(value = "SELECT * FROM notifications "
            + "WHERE user_id = :userId AND data_payload->>'transactionId' = :transactionId "
            + "AND data_payload->>'status' = :status "
            + "ORDER BY created_at DESC LIMIT 1",
            nativeQuery = true)
    java.util.Optional<Notification> findByUserAndTransaction(@Param("userId") String userId,
                                                              @Param("transactionId") String transactionId,
                                                              @Param("status") String status);

    @Transactional
    @Modifying
    @Query("UPDATE Notification n SET n.read = true, n.readAt = :readAt "
            + "WHERE n.userId = :userId AND n.id = :id")
    int markAsRead(@Param("userId") String userId, @Param("id") UUID id, @Param("readAt") Instant readAt);

    @Transactional
    @Modifying
    @Query("UPDATE Notification n SET n.read = true, n.readAt = :readAt "
            + "WHERE n.userId = :userId AND (:type IS NULL OR n.type = :type)")
    int markAllAsRead(@Param("userId") String userId, @Param("type") String type, @Param("readAt") Instant readAt);
}
