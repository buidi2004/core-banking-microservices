package com.fintech.notification.notification;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Component;

@Component
public class WebSocketNotifier {

    private static final Logger log = LoggerFactory.getLogger(WebSocketNotifier.class);

    private static final String WALLET_TOPIC = "/topic/wallets/%s/notifications";
    private static final String USER_TOPIC = "/topic/users/%s/notifications";
    private static final String ADMIN_TOPIC = "/topic/admin/notifications";
    private static final String TRANSACTIONS_TOPIC = "/topic/transactions";
    private static final String PROMOTIONS_TOPIC = "/topic/public/promotions";

    private final SimpMessagingTemplate messagingTemplate;

    public WebSocketNotifier(SimpMessagingTemplate messagingTemplate) {
        this.messagingTemplate = messagingTemplate;
    }

    public void pushToWallet(String walletId, NotificationPayload payload) {
        if (walletId == null || walletId.isBlank()) {
            return;
        }
        String destination = String.format(WALLET_TOPIC, walletId);
        send(destination, payload);
    }

    public void pushToUser(String userId, NotificationPayload payload) {
        if (userId == null || userId.isBlank()) {
            return;
        }
        String destination = String.format(USER_TOPIC, userId);
        send(destination, payload);
    }

    public void pushToAdmin(NotificationPayload payload) {
        if (payload == null) {
            return;
        }
        send(ADMIN_TOPIC, payload);
        send(TRANSACTIONS_TOPIC, payload);
    }

    public void pushPromotionsUpdated(String action, String promotionId) {
        try {
            java.util.Map<String, Object> signal = java.util.Map.of(
                    "type", "PROMOTIONS_UPDATED",
                    "action", action != null ? action : "UPDATED",
                    "promotionId", promotionId != null ? promotionId : "",
                    "timestamp", java.time.Instant.now().toString()
            );
            messagingTemplate.convertAndSend(PROMOTIONS_TOPIC, signal);
            messagingTemplate.convertAndSend(ADMIN_TOPIC, signal);
            log.info("Broadcasted promotion CMS update: action={}, id={}", action, promotionId);
        } catch (Exception e) {
            log.warn("Failed to broadcast promotion CMS update: {}", e.getMessage());
        }
    }

    private void send(String destination, NotificationPayload payload) {
        try {
            messagingTemplate.convertAndSend(destination, payload);
            log.info("Pushed WebSocket notification to {}", destination);
            log.debug("WebSocket payload: {}", payload);
        } catch (Exception e) {
            log.error("Failed to send WebSocket notification to {}", destination, e);
        }
    }
}
