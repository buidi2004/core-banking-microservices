package com.fintech.notification.amqp;

import com.fintech.notification.notification.NotificationPayload;
import com.fintech.notification.notification.WebSocketNotifier;
import com.fintech.wallet.domain.event.UserRegisteredEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;

/**
 * Lắng nghe sự kiện tạo tài khoản khách hàng mới (từ Mobile đăng ký hoặc Web Portal tạo tại quầy)
 * để đẩy thông báo realtime qua STOMP WebSocket tới Web Admin/Teller Portal.
 */
@Component
public class CustomerRegisteredNotificationListener {

    private static final Logger log = LoggerFactory.getLogger(CustomerRegisteredNotificationListener.class);
    private static final DateTimeFormatter TIME_FORMATTER =
            DateTimeFormatter.ofPattern("HH:mm dd/MM/yyyy").withZone(ZoneId.of("Asia/Ho_Chi_Minh"));

    private final WebSocketNotifier webSocketNotifier;

    public CustomerRegisteredNotificationListener(WebSocketNotifier webSocketNotifier) {
        this.webSocketNotifier = webSocketNotifier;
    }

    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(value = "notification.user.registered.queue", durable = "true"),
            exchange = @Exchange(value = "wallet.exchange", type = "topic"),
            key = "wallet.user.registered"
    ))
    public void onUserRegistered(UserRegisteredEvent event) {
        if (event == null || event.userId() == null) {
            return;
        }
        String nowStr = TIME_FORMATTER.format(Instant.now());
        String displayName = event.fullName() != null && !event.fullName().isBlank()
                ? event.fullName()
                : event.phone();
        NotificationPayload payload = new NotificationPayload(
                "CUST-" + event.userId(),
                event.userId(),
                "CUSTOMER_CREATED",
                "ACTIVE",
                event.userId(),
                BigDecimal.ZERO,
                "VND",
                BigDecimal.ZERO,
                "VND",
                nowStr,
                displayName,
                "Tài khoản khách hàng mới",
                "Khách hàng " + displayName + " (" + event.phone() + ") vừa được khởi tạo",
                event.userId(),
                event.phone(),
                BigDecimal.ZERO,
                nowStr
        );
        log.info("Pushing CUSTOMER_CREATED STOMP notification for userId={}", event.userId());
        webSocketNotifier.pushToAdmin(payload);
    }
}
