package com.fintech.notification.controller;

import com.fintech.notification.dto.PageResponse;
import com.fintech.notification.entity.Notification;
import com.fintech.notification.service.NotificationService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = NotificationController.class)
@AutoConfigureMockMvc(addFilters = false)
class NotificationControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private NotificationService notificationService;

    @Test
    @DisplayName("GET /api/v1/notifications/public - Trả thông báo công khai không cần X-User-Id")
    void getPublicNotifications_success() throws Exception {
        Notification item = Notification.create(
                NotificationService.PUBLIC_USER_ID,
                "SYSTEM",
                "Cảnh báo bảo mật",
                "Không chia sẻ OTP",
                "IN_APP",
                "{\"securityLevel\":\"HIGH\"}"
        );
        when(notificationService.getPublicNotifications(isNull(), eq(0), eq(20)))
                .thenReturn(PageResponse.of(List.of(item), 0, 20, 1L));

        mockMvc.perform(get("/api/v1/notifications/public"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.content[0].type").value("SYSTEM"))
                .andExpect(jsonPath("$.data.content[0].title").value("Cảnh báo bảo mật"));
    }

    @Test
    @DisplayName("GET /api/v1/notifications/public?type=BALANCE - Chặn type BALANCE bằng 400")
    void getPublicNotifications_rejectBalanceType() throws Exception {
        when(notificationService.getPublicNotifications(eq("BALANCE"), eq(0), eq(20)))
                .thenThrow(new IllegalArgumentException("Public notifications only support PROMOTION or SYSTEM"));

        mockMvc.perform(get("/api/v1/notifications/public").param("type", "BALANCE"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false));
    }

    @Test
    @DisplayName("GET /api/v1/notifications - Vẫn bắt buộc X-User-Id cho thông báo cá nhân")
    void getNotifications_requiresUserHeader() throws Exception {
        mockMvc.perform(get("/api/v1/notifications"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false));
    }
}
