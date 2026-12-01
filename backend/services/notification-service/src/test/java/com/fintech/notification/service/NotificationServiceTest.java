package com.fintech.notification.service;

import com.fintech.notification.dto.PageResponse;
import com.fintech.notification.entity.Notification;
import com.fintech.notification.repository.NotificationRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class NotificationServiceTest {

    @Mock
    private NotificationRepository notificationRepository;

    @InjectMocks
    private NotificationService notificationService;

    @Test
    @DisplayName("getPublicNotifications() trả cả PROMOTION và SYSTEM cho PUBLIC user")
    void getPublicNotifications_allTypes() {
        Notification sys = Notification.create("PUBLIC", "SYSTEM", "Thông báo hệ thống", "Nội dung", "IN_APP", "{}");
        when(notificationRepository.findByUserIdAndType(eq("PUBLIC"), anyString(), any(Pageable.class)))
                .thenReturn(Page.empty());
        when(notificationRepository.save(any(Notification.class))).thenAnswer(inv -> inv.getArgument(0));
        when(notificationRepository.findByUserIdAndTypeIn(eq("PUBLIC"), anyCollection(), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(sys)));

        PageResponse<Notification> result = notificationService.getPublicNotifications(null, 0, 20);

        assertEquals(1, result.getContent().size());
        assertEquals("SYSTEM", result.getContent().get(0).getType());
        verify(notificationRepository, times(4)).save(any(Notification.class));
        verify(notificationRepository).findByUserIdAndTypeIn(eq("PUBLIC"), argThat(c -> c.contains("PROMOTION") && c.contains("SYSTEM")), any(Pageable.class));
    }

    @Test
    @DisplayName("getPublicNotifications() từ chối BALANCE để bảo vệ riêng tư")
    void getPublicNotifications_rejectsBalance() {
        IllegalArgumentException ex = assertThrows(IllegalArgumentException.class,
                () -> notificationService.getPublicNotifications("BALANCE", 0, 20));
        assertTrue(ex.getMessage().contains("PROMOTION or SYSTEM"));
        verifyNoInteractions(notificationRepository);
    }

    @Test
    @DisplayName("getPublicNotifications() dùng cache in-memory ở lần gọi lặp lại để tránh query DB dư thừa")
    void getPublicNotifications_usesInMemoryCacheOnRepeatedCalls() {
        Notification sys = Notification.create("PUBLIC", "SYSTEM", "Thông báo hệ thống", "Nội dung", "IN_APP", "{}");
        when(notificationRepository.findByUserIdAndType(eq("PUBLIC"), eq("SYSTEM"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(sys)));

        PageResponse<Notification> first = notificationService.getPublicNotifications("SYSTEM", 0, 20);
        PageResponse<Notification> second = notificationService.getPublicNotifications("SYSTEM", 0, 20);

        assertEquals(1, first.getContent().size());
        assertEquals(1, second.getContent().size());
        verify(notificationRepository, times(2)).findByUserIdAndType(eq("PUBLIC"), eq("SYSTEM"), any(Pageable.class));
    }

    @Test
    @DisplayName("getNotifications() bỏ qua check ensurePromoAndSystem ở các lần đọc lặp lại của cùng user+type")
    void getNotifications_skipsRepeatedEnsureSeedChecks() {
        Notification promo = Notification.create("user-1", "PROMOTION", "Ưu đãi", "Nội dung", "IN_APP", "{}");
        when(notificationRepository.findByUserIdAndType(eq("user-1"), eq("PROMOTION"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(promo)));

        notificationService.getNotifications("user-1", "PROMOTION", 0, 20);
        notificationService.getNotifications("user-1", "PROMOTION", 0, 20);

        // Lần 1: 1 lần check seed + 1 lần fetch chính = 2; lần 2: chỉ 1 lần fetch chính = tổng 3 (thay vì 4)
        verify(notificationRepository, times(3)).findByUserIdAndType(eq("user-1"), eq("PROMOTION"), any(Pageable.class));
    }
}
