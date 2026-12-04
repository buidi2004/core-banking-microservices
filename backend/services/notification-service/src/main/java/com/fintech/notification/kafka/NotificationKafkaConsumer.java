package com.fintech.notification.kafka;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.notification.amqp.NotificationConsumer;
import com.fintech.notification.notification.NotificationPayload;
import com.fintech.notification.notification.WebSocketNotifier;
import com.fintech.wallet.domain.event.TransactionEvent;
import com.fintech.wallet.kafka.KafkaTopicConstants;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.support.Acknowledgment;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.UUID;

@Component
public class NotificationKafkaConsumer {

    private static final Logger log = LoggerFactory.getLogger(NotificationKafkaConsumer.class);
    private static final DateTimeFormatter TIME_FORMATTER =
            DateTimeFormatter.ofPattern("HH:mm dd/MM/yyyy").withZone(ZoneId.of("Asia/Ho_Chi_Minh"));

    public static final String TOPIC_CASH_DEPOSIT_COMPLETED = "banking.cash.deposit-completed.v1";
    public static final String TOPIC_CARD_AUTHORIZED = "banking.card.authorized.v1";
    public static final String TOPIC_CARD_DECLINED = "banking.card.declined.v1";
    public static final String TOPIC_CARD_STATUS_CHANGED = "banking.card.status-changed.v1";

    private final NotificationConsumer notificationConsumer;
    private final ObjectMapper objectMapper;
    private WebSocketNotifier webSocketNotifier;

    public NotificationKafkaConsumer(NotificationConsumer notificationConsumer, ObjectMapper objectMapper) {
        this.notificationConsumer = notificationConsumer;
        this.objectMapper = objectMapper;
    }

    @Autowired(required = false)
    void setWebSocketNotifier(WebSocketNotifier webSocketNotifier) {
        this.webSocketNotifier = webSocketNotifier;
    }

    @KafkaListener(
            topics = KafkaTopicConstants.TOPIC_EKYC_VERIFICATION_COMPLETED,
            groupId = KafkaConsumerConfig.CONSUMER_GROUP_ID,
            containerFactory = KafkaConsumerConfig.LISTENER_CONTAINER_FACTORY)
    public void onEkycCompletedEvent(ConsumerRecord<String, String> record, Acknowledgment acknowledgment) {
        try {
            if (webSocketNotifier == null || record.value() == null || record.value().isBlank()) {
                return;
            }
            JsonNode root = objectMapper.readTree(record.value());
            JsonNode node = root.hasNonNull("payload") ? root.get("payload") : root;
            if (node != null && node.isTextual()) {
                node = objectMapper.readTree(node.asText());
            }
            if (node == null) return;

            String userId = node.path("userId").asText(record.key() != null ? record.key() : "");
            String status = node.path("verificationStatus").asText("PENDING");
            String decision = node.path("decision").asText(status);
            String kycTier = node.path("kycTier").asText("UNVERIFIED");
            String maskedDoc = node.path("documentNumberMasked").asText("");
            String nowStr = TIME_FORMATTER.format(Instant.now());

            String title = "APPROVED".equalsIgnoreCase(status)
                    ? "eKYC đã tự động xác thực"
                    : "Cập nhật hồ sơ eKYC (" + status + ")";
            String body = "Khách hàng " + userId
                    + (!maskedDoc.isBlank() ? " • CCCD " + maskedDoc : "")
                    + " • Trạng thái: " + decision
                    + " • Hạng: " + kycTier;

            NotificationPayload payload = new NotificationPayload(
                    "EKYC-" + node.path("applicationId").asText(UUID.randomUUID().toString()),
                    node.path("sessionId").asText(userId),
                    "EKYC_COMPLETED",
                    status,
                    userId,
                    BigDecimal.ZERO,
                    "VND",
                    BigDecimal.ZERO,
                    "VND",
                    nowStr,
                    kycTier,
                    title,
                    body,
                    userId,
                    null,
                    BigDecimal.ZERO,
                    nowStr
            );
            webSocketNotifier.pushToAdmin(payload);
            if (!userId.isBlank()) {
                webSocketNotifier.pushToUser(userId, payload);
            }
            log.info("Pushed EKYC_COMPLETED STOMP notification for userId={} status={}", userId, status);
        } catch (Exception e) {
            log.warn("Failed to process Kafka eKYC event key={}: {}", record.key(), e.getMessage());
        } finally {
            acknowledgment.acknowledge();
        }
    }

    @KafkaListener(
            topics = {
                    KafkaTopicConstants.TOPIC_PAYMENT_TRANSACTION_LIFECYCLE,
                    KafkaTopicConstants.TOPIC_WALLET_BALANCE_CHANGED,
                    TOPIC_CASH_DEPOSIT_COMPLETED,
                    TOPIC_CARD_AUTHORIZED
            },
            groupId = KafkaConsumerConfig.CONSUMER_GROUP_ID,
            containerFactory = KafkaConsumerConfig.LISTENER_CONTAINER_FACTORY)
    public void onTransactionEvent(ConsumerRecord<String, String> record, Acknowledgment acknowledgment) {
        try {
            TransactionEvent event = parse(record.value(), record.topic());
            if (event != null) {
                notificationConsumer.onTransactionEvent(event);
                log.info("Kafka notification event consumed: topic={} partition={} offset={} key={} txId={}",
                        record.topic(), record.partition(), record.offset(), record.key(), event.getTransactionId());
            } else {
                log.debug("Kafka notification event skipped: topic={} partition={} offset={} key={}",
                        record.topic(), record.partition(), record.offset(), record.key());
            }
        } catch (Exception e) {
            log.error("Failed to process Kafka notification event: topic={} key={} payload={}",
                    record.topic(), record.key(), record.value(), e);
            throw e;
        } finally {
            acknowledgment.acknowledge();
        }
    }

    @KafkaListener(
            topics = {TOPIC_CARD_DECLINED, TOPIC_CARD_STATUS_CHANGED},
            groupId = KafkaConsumerConfig.CONSUMER_GROUP_ID,
            containerFactory = KafkaConsumerConfig.LISTENER_CONTAINER_FACTORY)
    public void onCardAlertEvent(ConsumerRecord<String, String> record, Acknowledgment acknowledgment) {
        try {
            if (webSocketNotifier == null || record.value() == null || record.value().isBlank()) {
                return;
            }
            JsonNode root = objectMapper.readTree(record.value());
            JsonNode node = root.hasNonNull("payload") ? root.get("payload") : root;
            if (node != null && node.isTextual()) {
                node = objectMapper.readTree(node.asText());
            }
            if (node == null) return;

            String userId = node.path("userId").asText("");
            String cardId = node.path("cardId").asText(record.key() != null ? record.key() : "");
            String nowStr = TIME_FORMATTER.format(Instant.now());

            String type;
            String status;
            String title;
            String body;
            if (TOPIC_CARD_DECLINED.equals(record.topic())) {
                type = "CARD_DECLINED";
                status = "DECLINED";
                String reason = node.path("declineReason").asText("Giao dịch thẻ bị từ chối");
                String amountStr = node.path("amountVnd").asText("0");
                title = "Giao dịch thẻ bị từ chối";
                body = "Thẻ " + node.path("maskedPan").asText(cardId) + " từ chối " + amountStr + " VND: " + reason;
            } else {
                type = "CARD_STATUS_CHANGED";
                status = node.path("newStatus").asText("UPDATED");
                title = "Cập nhật trạng thái thẻ";
                body = "Thẻ " + cardId + " đã chuyển trạng thái từ "
                        + node.path("previousStatus").asText("-") + " sang " + status;
            }

            NotificationPayload payload = new NotificationPayload(
                    node.path("authorizationId").asText("CARD-" + cardId),
                    root.path("eventId").asText(cardId),
                    type,
                    status,
                    cardId,
                    BigDecimal.ZERO,
                    "VND",
                    BigDecimal.ZERO,
                    "VND",
                    nowStr,
                    body,
                    title,
                    body,
                    cardId,
                    null,
                    BigDecimal.ZERO,
                    nowStr
            );
            webSocketNotifier.pushToAdmin(payload);
            if (!userId.isBlank()) {
                webSocketNotifier.pushToUser(userId, payload);
            }
        } catch (Exception e) {
            log.warn("Failed to process card alert topic={} key={}: {}", record.topic(), record.key(), e.getMessage());
        } finally {
            acknowledgment.acknowledge();
        }
    }

    public TransactionEvent parse(String payload) {
        return parse(payload, null);
    }

    public TransactionEvent parse(String payload, String topic) {
        if (payload == null || payload.isBlank()) {
            throw new IllegalArgumentException("Empty Kafka transaction event payload");
        }
        try {
            JsonNode root = objectMapper.readTree(payload);
            JsonNode eventNode = root.hasNonNull("payload") ? root.get("payload") : root;
            // Tương thích ngược: outbox cũ publish payload dưới dạng JSON string (double-encoded).
            if (eventNode != null && eventNode.isTextual()) {
                eventNode = objectMapper.readTree(eventNode.asText());
            }

            // 1. Xử lý sự kiện nạp tiền mặt tại quầy (Cash Deposit Completed)
            if (TOPIC_CASH_DEPOSIT_COMPLETED.equals(topic)
                    || (eventNode != null && "DepositCompletedEvent".equals(eventNode.path("eventType").asText()))) {
                return parseCashDepositEvent(eventNode, root);
            }

            // 2. Xử lý sự kiện biến động số dư ví từ Wallet Service (WalletBalanceChangedPayload)
            if (eventNode != null && eventNode.has("changeAmount") && eventNode.has("walletId")) {
                return parseWalletBalanceChanged(eventNode, root);
            }

            // 2.5. Xử lý sự kiện cấp phép chi tiêu thẻ từ card-service (Go :8087)
            if (TOPIC_CARD_AUTHORIZED.equals(topic)
                    || (eventNode != null && eventNode.has("authorizationId") && eventNode.has("cardId"))) {
                return parseCardAuthorizedEvent(eventNode, root);
            }

            // 3. Xử lý chuẩn TransactionEvent từ Payment Lifecycle (Outbox Relay)
            return objectMapper.treeToValue(eventNode, TransactionEvent.class);
        } catch (Exception e) {
            throw new IllegalArgumentException("Cannot deserialize Kafka transaction event", e);
        }
    }

    private TransactionEvent parseCashDepositEvent(JsonNode node, JsonNode root) {
        TransactionEvent tx = new TransactionEvent();
        String eventId = root.hasNonNull("eventId") ? root.get("eventId").asText() : UUID.randomUUID().toString();
        tx.setEventId(eventId);

        String depositCode = node.path("depositCode").asText(root.path("aggregateId").asText(null));
        if (depositCode == null || depositCode.isBlank()) {
            depositCode = "DEP-" + System.currentTimeMillis();
        }
        tx.setTransactionId(depositCode);
        tx.setType("DEPOSIT");
        tx.setStatus("SUCCESS");

        String account = node.path("accountNumber").asText("");
        tx.setTargetWalletId(account);
        if (node.hasNonNull("customerPhone")) {
            tx.setTargetPhone(node.get("customerPhone").asText());
        }

        long amountVal = node.path("amount").asLong(0);
        tx.setAmount(BigDecimal.valueOf(amountVal));
        tx.setFeeAmount(BigDecimal.ZERO);
        tx.setCurrency(node.path("currency").asText("VND"));

        if (node.hasNonNull("targetWalletId")) {
            tx.setTargetWalletId(node.get("targetWalletId").asText());
        }
        if (node.hasNonNull("targetUserId")) {
            tx.setTargetUserId(node.get("targetUserId").asText());
        }
        if (node.hasNonNull("balanceAfter")) {
            tx.setTargetBalanceAfter(BigDecimal.valueOf(node.get("balanceAfter").asLong()));
        } else if (node.hasNonNull("targetBalanceAfter")) {
            tx.setTargetBalanceAfter(BigDecimal.valueOf(node.get("targetBalanceAfter").asLong()));
        }

        String branchId = node.path("branchId").asText("");
        String customerName = node.path("customerName").asText("");
        String note = "Nạp tiền mặt tại quầy " + branchId + (!customerName.isBlank() ? " - " + customerName : "");
        tx.setNote(note);

        long timestamp = node.path("timestamp").asLong(0);
        tx.setOccurredAt(timestamp > 0 ? Instant.ofEpochMilli(timestamp) : Instant.now());
        return tx;
    }

    private TransactionEvent parseWalletBalanceChanged(JsonNode node, JsonNode root) {
        String changeType = node.path("changeType").asText("ADJUSTMENT").toUpperCase();
        // Bỏ qua RESERVE / RELEASE (giữ chỗ) và ACCOUNT_CLOSURE (ví đã đóng, không gửi thông báo rác).
        if ("RESERVE".equals(changeType) || "RELEASE".equals(changeType)
                || "ACCOUNT_CLOSURE".equals(changeType)) {
            return null;
        }

        TransactionEvent tx = new TransactionEvent();
        String eventId = root.hasNonNull("eventId") ? root.get("eventId").asText() : UUID.randomUUID().toString();
        tx.setEventId(eventId);

        String txId = node.path("transactionId").asText(null);
        if (txId == null || txId.isBlank()) {
            txId = "BAL-" + UUID.randomUUID().toString().substring(0, 8);
        }
        tx.setTransactionId(txId);

        BigDecimal changeAmount = new BigDecimal(node.path("changeAmount").asText("0"));
        BigDecimal newBalance = new BigDecimal(node.path("newBalance").asText("0"));
        String currency = node.path("currency").asText("VND");
        String walletId = node.path("walletId").asText("");

        tx.setAmount(changeAmount.abs());
        tx.setFeeAmount(BigDecimal.ZERO);
        tx.setCurrency(currency);
        tx.setStatus("SUCCESS");
        tx.setOccurredAt(Instant.now());

        boolean isDeduct = changeAmount.compareTo(BigDecimal.ZERO) < 0
                || "TRANSFER_OUT".equals(changeType)
                || "WITHDRAWAL".equals(changeType)
                || "FEE_CHARGE".equals(changeType);

        if (isDeduct) {
            tx.setType(changeType);
            tx.setSourceWalletId(walletId);
            tx.setSourceBalanceAfter(newBalance);
        } else {
            tx.setType(changeType);
            tx.setTargetWalletId(walletId);
            tx.setTargetBalanceAfter(newBalance);
        }
        return tx;
    }

    private TransactionEvent parseCardAuthorizedEvent(JsonNode node, JsonNode root) {
        if (node == null || !node.path("approved").asBoolean(true)) {
            return null;
        }
        TransactionEvent tx = new TransactionEvent();
        String eventId = root.hasNonNull("eventId") ? root.get("eventId").asText() : UUID.randomUUID().toString();
        String authId = node.path("authorizationId").asText("CARD-" + UUID.randomUUID());
        String cardId = node.path("cardId").asText("");
        String reservationId = node.path("walletReservationId").asText("");
        String sourceAccount = !reservationId.isBlank() ? reservationId : cardId;
        String userId = node.path("userId").asText("");
        BigDecimal amt = new BigDecimal(node.path("amountVnd").asText("0")).abs();
        String merchant = node.path("merchantId").asText("");
        String maskedPan = node.path("maskedPan").asText(cardId);

        tx.setEventId(eventId);
        tx.setTransactionId(authId);
        tx.setType("CARD_PAYMENT");
        tx.setStatus("SUCCESS");
        tx.setSourceWalletId(sourceAccount);
        tx.setSourceUserId(userId);
        tx.setAmount(amt);
        tx.setFeeAmount(BigDecimal.ZERO);
        tx.setCurrency(node.path("currency").asText("VND"));
        tx.setNote("Thanh toán thẻ " + maskedPan + (!merchant.isBlank() ? " tại " + merchant : ""));
        tx.setOccurredAt(Instant.now());
        return tx;
    }
}
